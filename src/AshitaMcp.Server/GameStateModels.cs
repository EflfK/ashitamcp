using System.Text.Json.Serialization;

namespace AshitaMcp.Server;

public interface ISchemaSnapshot
{
    int Schema { get; }
}

public sealed record PlayerSnapshot(
    [property: JsonPropertyName("schema")] int Schema,
    [property: JsonPropertyName("capturedAt")] DateTimeOffset CapturedAt,
    [property: JsonPropertyName("character")] string? Character,
    [property: JsonPropertyName("loginStatus")] int? LoginStatus,
    [property: JsonPropertyName("nationId")] int? NationId,
    [property: JsonPropertyName("nationName")] string? NationName,
    [property: JsonPropertyName("rank")] int? Rank,
    [property: JsonPropertyName("rankPoints")] int? RankPoints,
    [property: JsonPropertyName("mainJobId")] int? MainJobId,
    [property: JsonPropertyName("mainJob")] string? MainJob,
    [property: JsonPropertyName("mainJobLevel")] int? MainJobLevel,
    [property: JsonPropertyName("subJobId")] int? SubJobId,
    [property: JsonPropertyName("subJob")] string? SubJob,
    [property: JsonPropertyName("subJobLevel")] int? SubJobLevel,
    [property: JsonPropertyName("zoneId")] int? ZoneId,
    [property: JsonPropertyName("zoneName")] string? ZoneName,
    [property: JsonPropertyName("position")] PlayerPosition? Position) : ISchemaSnapshot;

public sealed record PlayerPosition(
    [property: JsonPropertyName("targetIndex")] int? TargetIndex,
    [property: JsonPropertyName("x")] double? X,
    [property: JsonPropertyName("y")] double? Y,
    [property: JsonPropertyName("z")] double? Z,
    [property: JsonPropertyName("yaw")] double? Yaw);

public sealed record KeyItemsSnapshot(
    [property: JsonPropertyName("schema")] int Schema,
    [property: JsonPropertyName("capturedAt")] DateTimeOffset CapturedAt,
    [property: JsonPropertyName("character")] string? Character,
    [property: JsonPropertyName("items")] IReadOnlyList<KeyItemState> Items) : ISchemaSnapshot;

public sealed record KeyItemState(
    [property: JsonPropertyName("query")] string Query,
    [property: JsonPropertyName("id")] int? Id,
    [property: JsonPropertyName("name")] string Name,
    [property: JsonPropertyName("has")] bool? Has,
    [property: JsonPropertyName("resolved")] bool Resolved,
    [property: JsonPropertyName("ownershipSource")] string? OwnershipSource,
    [property: JsonPropertyName("warning")] string? Warning);

public sealed record GameStateSnapshot(
    [property: JsonPropertyName("schema")] int Schema,
    [property: JsonPropertyName("capturedAt")] DateTimeOffset CapturedAt,
    [property: JsonPropertyName("player")] PlayerSnapshot Player,
    [property: JsonPropertyName("keyItems")] KeyItemsSnapshot KeyItems) : ISchemaSnapshot;
