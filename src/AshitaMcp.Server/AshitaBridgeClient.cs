using System.Text.Json;

namespace AshitaMcp.Server;

public static class AshitaBridgeClient
{
    public const int CurrentSchema = 1;

    private static readonly HttpClient Http = new()
    {
        Timeout = TimeSpan.FromSeconds(3),
    };

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNameCaseInsensitive = true,
        WriteIndented = false,
    };

    public static string GetBaseUrl()
    {
        var overrideUrl = Environment.GetEnvironmentVariable("ASHITAMCP_BASE_URL");
        if (!string.IsNullOrWhiteSpace(overrideUrl))
        {
            return overrideUrl.TrimEnd('/');
        }

        return "http://127.0.0.1:19771";
    }

    public static BridgeStatusResult ReadStatus()
    {
        var baseUrl = GetBaseUrl();

        try
        {
            var body = Http.GetStringAsync($"{baseUrl}/status").GetAwaiter().GetResult();
            return BridgeStatusResult.Success(baseUrl, body);
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or InvalidOperationException)
        {
            return BridgeStatusResult.Failure(baseUrl, $"Could not reach Ashita addon at {baseUrl}/status. Load it with /addon load ashitamcp. {ex.Message}");
        }
    }

    public static BridgeStatusResult ReadRawEndpoint(string endpoint, string label)
    {
        var baseUrl = GetBaseUrl();
        var normalizedEndpoint = endpoint.StartsWith('/') ? endpoint : $"/{endpoint}";

        try
        {
            var body = Http.GetStringAsync($"{baseUrl}{normalizedEndpoint}").GetAwaiter().GetResult();
            return BridgeStatusResult.Success(baseUrl, body);
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or InvalidOperationException)
        {
            return BridgeStatusResult.Failure(baseUrl, $"Could not read {label} from Ashita addon at {baseUrl}{normalizedEndpoint}. Load it with /addon load ashitamcp. {ex.Message}");
        }
    }

    public static BridgeInventoryResult ReadInventory()
    {
        var baseUrl = GetBaseUrl();

        try
        {
            using var stream = Http.GetStreamAsync($"{baseUrl}/inventory").GetAwaiter().GetResult();
            var snapshot = JsonSerializer.Deserialize<InventorySnapshot>(stream, JsonOptions);

            if (snapshot is null)
            {
                return BridgeInventoryResult.Failure(baseUrl, "Ashita addon returned an empty inventory response.");
            }

            if (snapshot.Schema != CurrentSchema)
            {
                return BridgeInventoryResult.Failure(baseUrl, $"Unsupported inventory schema {snapshot.Schema}; expected {CurrentSchema}.");
            }

            return BridgeInventoryResult.Success(baseUrl, snapshot);
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or InvalidOperationException or JsonException)
        {
            return BridgeInventoryResult.Failure(baseUrl, $"Could not read inventory from Ashita addon at {baseUrl}/inventory. Load it with /addon load ashitamcp. {ex.Message}");
        }
    }

    public static BridgePlayerResult ReadPlayer()
    {
        var baseUrl = GetBaseUrl();
        var read = ReadSchemaEndpoint<PlayerSnapshot>(baseUrl, "player", "/player");
        return new BridgePlayerResult(read.Ok, read.BaseUrl, read.Snapshot, read.Error);
    }

    public static BridgeKeyItemsResult ReadKeyItems(IEnumerable<string>? names = null)
    {
        var baseUrl = GetBaseUrl();
        var endpoint = "/key-items";
        var requestedNames = names?
            .Where(n => !string.IsNullOrWhiteSpace(n))
            .Select(n => n.Trim())
            .ToArray();

        if (requestedNames is { Length: > 0 })
        {
            endpoint = $"/key-items?names={Uri.EscapeDataString(string.Join(",", requestedNames))}";
        }

        var read = ReadSchemaEndpoint<KeyItemsSnapshot>(baseUrl, "key items", endpoint);
        return new BridgeKeyItemsResult(read.Ok, read.BaseUrl, read.Snapshot, read.Error);
    }

    public static BridgeGameStateResult ReadGameState()
    {
        var baseUrl = GetBaseUrl();
        var read = ReadSchemaEndpoint<GameStateSnapshot>(baseUrl, "game state", "/game-state");
        return new BridgeGameStateResult(read.Ok, read.BaseUrl, read.Snapshot, read.Error);
    }

    private static BridgeSnapshotResult<T> ReadSchemaEndpoint<T>(string baseUrl, string label, string endpoint)
        where T : ISchemaSnapshot
    {
        try
        {
            using var stream = Http.GetStreamAsync($"{baseUrl}{endpoint}").GetAwaiter().GetResult();
            var snapshot = JsonSerializer.Deserialize<T>(stream, JsonOptions);

            if (snapshot is null)
            {
                return BridgeSnapshotResult<T>.Failure(baseUrl, $"Ashita addon returned an empty {label} response.");
            }

            if (snapshot.Schema != CurrentSchema)
            {
                return BridgeSnapshotResult<T>.Failure(baseUrl, $"Unsupported {label} schema {snapshot.Schema}; expected {CurrentSchema}.");
            }

            return BridgeSnapshotResult<T>.Success(baseUrl, snapshot);
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or InvalidOperationException or JsonException)
        {
            return BridgeSnapshotResult<T>.Failure(baseUrl, $"Could not read {label} from Ashita addon at {baseUrl}{endpoint}. Load it with /addon load ashitamcp. {ex.Message}");
        }
    }
}

public sealed record BridgeStatusResult(
    bool Ok,
    string BaseUrl,
    string? Json,
    string? Error)
{
    public static BridgeStatusResult Success(string baseUrl, string json) =>
        new(true, baseUrl, json, null);

    public static BridgeStatusResult Failure(string baseUrl, string error) =>
        new(false, baseUrl, null, error);
}

public sealed record BridgeInventoryResult(
    bool Ok,
    string BaseUrl,
    InventorySnapshot? Snapshot,
    string? Error)
{
    public static BridgeInventoryResult Success(string baseUrl, InventorySnapshot snapshot) =>
        new(true, baseUrl, snapshot, null);

    public static BridgeInventoryResult Failure(string baseUrl, string error) =>
        new(false, baseUrl, null, error);
}

public sealed record BridgeSnapshotResult<T>(
    bool Ok,
    string BaseUrl,
    T? Snapshot,
    string? Error)
{
    public static BridgeSnapshotResult<T> Success(string baseUrl, T snapshot) =>
        new(true, baseUrl, snapshot, null);

    public static BridgeSnapshotResult<T> Failure(string baseUrl, string error) =>
        new(false, baseUrl, default, error);
}

public sealed record BridgePlayerResult(
    bool Ok,
    string BaseUrl,
    PlayerSnapshot? Snapshot,
    string? Error);

public sealed record BridgeKeyItemsResult(
    bool Ok,
    string BaseUrl,
    KeyItemsSnapshot? Snapshot,
    string? Error);

public sealed record BridgeGameStateResult(
    bool Ok,
    string BaseUrl,
    GameStateSnapshot? Snapshot,
    string? Error);
