using System.ComponentModel;
using System.Text.Json;
using ModelContextProtocol.Server;

namespace AshitaMcp.Server;

[McpServerToolType]
public static class GameStateTools
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = false,
    };

    [McpServerTool]
    [Description("Returns read-only player state: character, nation/rank, jobs, zone, and position. Returns JSON.")]
    public static string player_state()
    {
        var read = AshitaBridgeClient.ReadPlayer();
        if (!read.Ok || read.Snapshot is null)
        {
            return ErrorJson(read.BaseUrl, read.Error);
        }

        return JsonSerializer.Serialize(new
        {
            ok = true,
            read.Snapshot.Character,
            read.Snapshot.CapturedAt,
            player = read.Snapshot,
        }, JsonOptions);
    }

    [McpServerTool]
    [Description("Checks one or more key items by exact/near resource name or numeric id. Names can be comma-separated. Returns JSON.")]
    public static string key_item_check(
        [Description("Key item name/id or a comma-separated list, such as 'Rhapsody in White,Chocobo license'.")] string names)
    {
        if (string.IsNullOrWhiteSpace(names))
        {
            return JsonSerializer.Serialize(new { ok = false, error = "At least one key item name or id is required." }, JsonOptions);
        }

        var requested = names
            .Split(',', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries)
            .ToArray();

        var read = AshitaBridgeClient.ReadKeyItems(requested);
        if (!read.Ok || read.Snapshot is null)
        {
            return ErrorJson(read.BaseUrl, read.Error);
        }

        return JsonSerializer.Serialize(new
        {
            ok = true,
            read.Snapshot.Character,
            read.Snapshot.CapturedAt,
            items = read.Snapshot.Items,
        }, JsonOptions);
    }

    [McpServerTool]
    [Description("Returns a read-only game-state snapshot: player state plus curated mission-relevant key items. Returns JSON.")]
    public static string game_state()
    {
        var read = AshitaBridgeClient.ReadGameState();
        if (!read.Ok || read.Snapshot is null)
        {
            return ErrorJson(read.BaseUrl, read.Error);
        }

        return JsonSerializer.Serialize(new
        {
            ok = true,
            read.Snapshot.CapturedAt,
            state = read.Snapshot,
        }, JsonOptions);
    }

    private static string ErrorJson(string baseUrl, string? error) =>
        JsonSerializer.Serialize(new
        {
            ok = false,
            baseUrl,
            error,
        }, JsonOptions);
}
