using System.Text.Json.Serialization;

namespace AshitaMcp.Server;

public sealed record InventorySnapshot(
    [property: JsonPropertyName("schema")] int Schema,
    [property: JsonPropertyName("capturedAt")] DateTimeOffset CapturedAt,
    [property: JsonPropertyName("character")] string? Character,
    [property: JsonPropertyName("containers")] IReadOnlyList<InventoryContainer> Containers) : ISchemaSnapshot;

public sealed record InventoryContainer(
    [property: JsonPropertyName("id")] int Id,
    [property: JsonPropertyName("name")] string Name,
    [property: JsonPropertyName("max")] int Max,
    [property: JsonPropertyName("count")] int Count,
    [property: JsonPropertyName("items")] IReadOnlyList<InventoryItem> Items);

public sealed record InventoryItem(
    [property: JsonPropertyName("slot")] int Slot,
    [property: JsonPropertyName("id")] int Id,
    [property: JsonPropertyName("index")] int Index,
    [property: JsonPropertyName("name")] string Name,
    [property: JsonPropertyName("count")] int Count,
    [property: JsonPropertyName("flags")] long Flags,
    [property: JsonPropertyName("price")] long Price);
