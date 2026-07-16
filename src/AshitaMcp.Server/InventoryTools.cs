using System.ComponentModel;
using System.Text.Json;
using ModelContextProtocol.Server;

namespace AshitaMcp.Server;

[McpServerToolType]
public static class InventoryTools
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = false,
    };

    [McpServerTool]
    [Description("Returns the Ashita MCP addon endpoint status without reading inventory.")]
    public static string bridge_status()
    {
        var status = AshitaBridgeClient.ReadStatus();
        if (!status.Ok || status.Json is null)
        {
            return JsonSerializer.Serialize(new
            {
                ok = false,
                baseUrl = status.BaseUrl,
                error = status.Error,
            }, JsonOptions);
        }

        return status.Json;
    }

    [McpServerTool]
    [Description("Lists inventory items from all containers or from one container name/id. Returns JSON.")]
    public static string inventory_list(
        [Description("Optional container name or id, such as Inventory, Safe, Wardrobe, or 0.")] string? container = null)
    {
        var read = ReadSnapshotOrJsonError();
        if (read.ErrorJson is not null)
        {
            return read.ErrorJson;
        }

        var containers = FilterContainers(read.Snapshot!, container).ToArray();
        if (container is not null && containers.Length == 0)
        {
            return JsonSerializer.Serialize(new
            {
                ok = false,
                error = $"No container matched '{container}'.",
                containers = read.Snapshot!.Containers.Select(c => new { c.Id, c.Name }),
            }, JsonOptions);
        }

        return JsonSerializer.Serialize(new
        {
            ok = true,
            character = read.Snapshot!.Character,
            capturedAt = read.Snapshot.CapturedAt,
            containers = containers.Select(c => new
            {
                c.Id,
                c.Name,
                c.Max,
                c.Count,
                items = c.Items.Select(ToResultItem),
            }),
        }, JsonOptions);
    }

    [McpServerTool]
    [Description("Returns aggregate inventory slot usage, item totals, and duplicate stacks from the local Ashita addon. Returns JSON.")]
    public static string inventory_summary(
        [Description("When true, include aggregated item totals. Defaults to true.")] bool includeItems = true,
        [Description("Maximum item-total records to return. Defaults to 250 and is capped by the addon at 1000.")] int limit = 250,
        [Description("Maximum duplicate-stack records to return. Defaults to 100 and is capped by the addon at 1000.")] int duplicateLimit = 100)
    {
        var endpoint = WithQuery(
            "/inventory-summary",
            ("includeItems", includeItems ? "true" : "false"),
            ("limit", limit.ToString()),
            ("duplicateLimit", duplicateLimit.ToString()));

        return ReadEndpoint(endpoint, "inventory summary");
    }

    [McpServerTool]
    [Description("Searches inventory item names or ids across all containers or one container. Returns JSON.")]
    public static string inventory_search(
        [Description("Case-insensitive item name fragment or numeric item id.")] string query,
        [Description("Optional container name or id, such as Inventory, Safe, Wardrobe, or 0.")] string? container = null)
    {
        if (string.IsNullOrWhiteSpace(query))
        {
            return JsonSerializer.Serialize(new { ok = false, error = "Query is required." }, JsonOptions);
        }

        var read = ReadSnapshotOrJsonError();
        if (read.ErrorJson is not null)
        {
            return read.ErrorJson;
        }

        var queryText = query.Trim();
        var queryIsId = int.TryParse(queryText, out var queryId);
        var matches = FilterContainers(read.Snapshot!, container)
            .SelectMany(c => c.Items
                .Where(i => queryIsId
                    ? i.Id == queryId
                    : i.Name.Contains(queryText, StringComparison.OrdinalIgnoreCase))
                .Select(i => ToResultItem(i, c)))
            .ToArray();

        return JsonSerializer.Serialize(new
        {
            ok = true,
            query = queryText,
            character = read.Snapshot!.Character,
            capturedAt = read.Snapshot.CapturedAt,
            matches,
        }, JsonOptions);
    }

    [McpServerTool]
    [Description("Counts matching inventory items by item name fragment or numeric item id. Returns JSON.")]
    public static string inventory_count(
        [Description("Case-insensitive item name fragment or numeric item id.")] string item)
    {
        if (string.IsNullOrWhiteSpace(item))
        {
            return JsonSerializer.Serialize(new { ok = false, error = "Item name or id is required." }, JsonOptions);
        }

        var read = ReadSnapshotOrJsonError();
        if (read.ErrorJson is not null)
        {
            return read.ErrorJson;
        }

        var query = item.Trim();
        var queryIsId = int.TryParse(query, out var queryId);
        var matchedItems = read.Snapshot!.Containers
            .SelectMany(c => c.Items
                .Where(i => queryIsId
                    ? i.Id == queryId
                    : i.Name.Contains(query, StringComparison.OrdinalIgnoreCase))
                .Select(i => new { Item = i, Container = c }))
            .ToArray();
        var matches = matchedItems
            .Select(i => ToResultItem(i.Item, i.Container))
            .ToArray();

        return JsonSerializer.Serialize(new
        {
            ok = true,
            query,
            total = matchedItems.Sum(i => i.Item.Count),
            stacks = matches.Length,
            matches,
        }, JsonOptions);
    }

    [McpServerTool]
    [Description("Gets one item by container name/id and slot number. Returns JSON.")]
    public static string inventory_get_item(
        [Description("Container name or id, such as Inventory, Safe, Wardrobe, or 0.")] string container,
        [Description("Slot number in the Ashita inventory container.")] int slot)
    {
        if (string.IsNullOrWhiteSpace(container))
        {
            return JsonSerializer.Serialize(new { ok = false, error = "Container is required." }, JsonOptions);
        }

        var read = ReadSnapshotOrJsonError();
        if (read.ErrorJson is not null)
        {
            return read.ErrorJson;
        }

        var matchedContainer = FilterContainers(read.Snapshot!, container).FirstOrDefault();
        if (matchedContainer is null)
        {
            return JsonSerializer.Serialize(new { ok = false, error = $"No container matched '{container}'." }, JsonOptions);
        }

        var item = matchedContainer.Items.FirstOrDefault(i => i.Slot == slot);
        return JsonSerializer.Serialize(new
        {
            ok = item is not null,
            container = new { matchedContainer.Id, matchedContainer.Name },
            slot,
            item = item is null ? null : ToResultItem(item, matchedContainer),
            error = item is null ? "No item was present in that slot." : null,
        }, JsonOptions);
    }

    private static (InventorySnapshot? Snapshot, string? ErrorJson) ReadSnapshotOrJsonError()
    {
        var read = AshitaBridgeClient.ReadInventory();
        if (read.Ok && read.Snapshot is not null)
        {
            return (read.Snapshot, null);
        }

        return (null, JsonSerializer.Serialize(new
        {
            ok = false,
            baseUrl = read.BaseUrl,
            error = read.Error,
        }, JsonOptions));
    }

    private static IEnumerable<InventoryContainer> FilterContainers(InventorySnapshot snapshot, string? container)
    {
        if (string.IsNullOrWhiteSpace(container))
        {
            return snapshot.Containers;
        }

        var value = container.Trim();
        if (int.TryParse(value, out var id))
        {
            return snapshot.Containers.Where(c => c.Id == id);
        }

        return snapshot.Containers.Where(c =>
            c.Name.Equals(value, StringComparison.OrdinalIgnoreCase) ||
            c.Name.Contains(value, StringComparison.OrdinalIgnoreCase));
    }

    private static object ToResultItem(InventoryItem item) => new
    {
        slot = item.Slot,
        id = item.Id,
        index = item.Index,
        name = item.Name,
        count = item.Count,
        flags = item.Flags,
        price = item.Price,
    };

    private static object ToResultItem(InventoryItem item, InventoryContainer container) => new
    {
        containerId = container.Id,
        containerName = container.Name,
        slot = item.Slot,
        id = item.Id,
        index = item.Index,
        name = item.Name,
        count = item.Count,
        flags = item.Flags,
        price = item.Price,
    };

    private static string ReadEndpoint(string endpoint, string label)
    {
        var read = AshitaBridgeClient.ReadRawEndpoint(endpoint, label);
        if (read.Ok && read.Json is not null)
        {
            return read.Json;
        }

        return JsonSerializer.Serialize(new
        {
            ok = false,
            read.BaseUrl,
            read.Error,
        }, JsonOptions);
    }

    private static string WithQuery(string path, params (string Key, string? Value)[] values)
    {
        var parts = values
            .Where(value => !string.IsNullOrWhiteSpace(value.Value))
            .Select(value => $"{Uri.EscapeDataString(value.Key)}={Uri.EscapeDataString(value.Value!)}")
            .ToArray();

        if (parts.Length == 0)
        {
            return path;
        }

        return $"{path}?{string.Join("&", parts)}";
    }
}
