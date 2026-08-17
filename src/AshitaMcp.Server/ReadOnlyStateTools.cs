using System.ComponentModel;
using System.Text.Json;
using ModelContextProtocol.Server;

namespace AshitaMcp.Server;

[McpServerToolType]
public static class ReadOnlyStateTools
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = false,
    };

    [McpServerTool]
    [Description("Returns the current target, subtarget, focus target, and target window state from AshitaCore. Returns JSON.")]
    public static string target_state() =>
        ReadEndpoint("/target-state", "target state");

    [McpServerTool]
    [Description("Returns the local player's current gil balance from AshitaCore. Returns JSON.")]
    public static string wallet_state() =>
        ReadEndpoint("/wallet", "wallet state");

    [McpServerTool]
    [Description("Returns read-only currency state: gil, directly readable point balances, currency-like inventory items, and passively observed CatsEyeXI currency entries. Returns JSON.")]
    public static string currency_state() =>
        ReadEndpoint("/currency-state", "currency state");

    [McpServerTool]
    [Description("Returns read-only Records of Eminence state: selected objectives and progress, limited-time objective, completion-page coverage/count, Sparks, Unity Accolades, and recent passively observed RoE events. Names and targets are included when learned from client messages. Returns JSON.")]
    public static string records_of_eminence_state(
        [Description("Maximum recent RoE events to include. Defaults to 20 and is capped by the addon at 50. Use 0 to omit events.")] int eventLimit = 20)
    {
        var endpoint = WithQuery("/records-of-eminence-state", ("eventLimit", eventLimit.ToString()));
        return ReadEndpoint(endpoint, "Records of Eminence state");
    }

    [McpServerTool]
    [Description("Queries passively known Records of Eminence objectives by id or status. Returns selected progress, learned name/target metadata, and completion flags when the relevant completion page has been observed. Never starts, cancels, or claims objectives. Returns JSON.")]
    public static string records_of_eminence_objectives(
        [Description("Optional comma-separated objective ids. When omitted, returns selected objectives plus objectives learned from client messages; with completedOnly, scans observed completion flags.")] string? ids = null,
        [Description("When true, return only currently selected objectives.")] bool selectedOnly = false,
        [Description("When true, return only objectives whose completion flag is set in observed data.")] bool completedOnly = false,
        [Description("Maximum objectives to return. Defaults to 200 and is capped by the addon at 500.")] int limit = 200)
    {
        var endpoint = WithQuery(
            "/records-of-eminence-objectives",
            ("ids", ids),
            ("selectedOnly", selectedOnly ? "true" : null),
            ("completedOnly", completedOnly ? "true" : null),
            ("limit", limit.ToString()));
        return ReadEndpoint(endpoint, "Records of Eminence objectives");
    }

    [McpServerTool]
    [Description("Returns the configured respawn Home Point plus registered Home Point warp destinations decoded from AshitaCore. Returns JSON.")]
    public static string home_point_state() =>
        ReadEndpoint("/home-point-state", "home point state");

    [McpServerTool]
    [Description("Returns registered Survival Guide travel-book destinations decoded from AshitaCore's read-only travel registration masks. Returns JSON.")]
    public static string survival_guide_state() =>
        ReadEndpoint("/survival-guide-state", "survival guide state");

    [McpServerTool]
    [Description("Returns passively observed Runic Portal staging-point registrations, including whether Nyzul Isle is registered. Manually opening the Runic Portal menu in Aht Urhgan Whitegate refreshes this read-only state. Returns JSON.")]
    public static string runic_portal_state() =>
        ReadEndpoint("/runic-portal-state", "Runic Portal state");

    [McpServerTool]
    [Description("Returns the player's current zone, local position, heading, movement speed, and self entity state from AshitaCore. Returns JSON.")]
    public static string position_state() =>
        ReadEndpoint("/position-state", "position state");

    [McpServerTool]
    [Description("Returns party and alliance member HP/MP/TP, jobs, zone, and target indexes from AshitaCore. Returns JSON.")]
    public static string party_state() =>
        ReadEndpoint("/party-state", "party state");

    [McpServerTool]
    [Description("Returns the local player's current buffs plus active ability and spell recasts. Returns JSON.")]
    public static string buffs_and_recasts(
        [Description("When true, include zero-value spell and ability timers. Defaults to false because that response is large.")] bool includeZero = false)
    {
        var endpoint = WithQuery("/buffs-and-recasts", ("includeZero", includeZero ? "true" : null));
        return ReadEndpoint(endpoint, "buffs and recasts");
    }

    [McpServerTool]
    [Description("Checks whether the player knows explicit spells, abilities, weapon skills, traits, or pet commands. Returns JSON.")]
    public static string known_spells_abilities(
        [Description("Optional comma-separated spell names or ids, such as 'Sneak,Invisible,Warp'.")] string? spells = null,
        [Description("Optional comma-separated ability names or ids, such as 'Provoke,Steal'.")] string? abilities = null,
        [Description("Optional comma-separated weapon skill names or ids. Numeric ids are the most reliable.")] string? weaponSkills = null,
        [Description("Optional comma-separated trait ids. Numeric ids are required by AshitaCore.")] string? traits = null,
        [Description("Optional comma-separated pet command names or ids. Numeric ids are the most reliable.")] string? petCommands = null)
    {
        var endpoint = WithQuery(
            "/known-spells-abilities",
            ("spells", spells),
            ("abilities", abilities),
            ("weaponSkills", weaponSkills),
            ("traits", traits),
            ("petCommands", petCommands));

        return ReadEndpoint(endpoint, "known spells and abilities");
    }

    [McpServerTool]
    [Description("Looks up local Ashita resource-table entries by id or name. Supports item, spell, ability, status/buff, zone, and key_item. Returns JSON.")]
    public static string resource_lookup(
        [Description("Resource type to read: item, spell, ability, status or buff, zone, or key_item.")] string type,
        [Description("Optional numeric resource id. Use this when decoding raw ids from other AshitaMCP reads.")] int? id = null,
        [Description("Optional exact name or case-insensitive name fragment. Use this when finding ids for config/debugging.")] string? name = null,
        [Description("Maximum name-fragment matches to return. Defaults to 10 and is capped by the addon at 50.")] int limit = 10,
        [Description("Optional maximum id to scan for name-fragment lookup. Exact id lookup is not affected. Item scans default to 8192 and are capped at 65535.")] int? scanMax = null)
    {
        if (string.IsNullOrWhiteSpace(type))
        {
            return JsonSerializer.Serialize(new { ok = false, error = "Resource type is required." }, JsonOptions);
        }

        if (id is null && string.IsNullOrWhiteSpace(name))
        {
            return JsonSerializer.Serialize(new { ok = false, error = "Provide either id or name." }, JsonOptions);
        }

        var endpoint = WithQuery(
            "/resource-lookup",
            ("type", type),
            ("id", id?.ToString()),
            ("name", name),
            ("limit", limit.ToString()),
            ("scanMax", scanMax?.ToString()));

        return ReadEndpoint(endpoint, "resource lookup");
    }

    [McpServerTool]
    [Description("Returns the player's currently equipped items by equipment slot. Returns JSON.")]
    public static string equipment_state() =>
        ReadEndpoint("/equipment-state", "equipment state");

    [McpServerTool]
    [Description("Returns visible rendered entities near the player, bounded by distance and count. Returns JSON.")]
    public static string visible_entities(
        [Description("Maximum rendered-entity distance to return. Defaults to 50 and is capped by the addon at 100.")] int? maxDistance = null,
        [Description("Maximum entities to return. Defaults to 50 and is capped by the addon at 100.")] int? limit = null,
        [Description("When true, include the local player in the visible-entity list. Defaults to false.")] bool includeSelf = false)
    {
        var endpoint = WithQuery(
            "/visible-entities",
            ("maxDistance", maxDistance?.ToString()),
            ("limit", limit?.ToString()),
            ("includeSelf", includeSelf ? "true" : null));

        return ReadEndpoint(endpoint, "visible entities");
    }

    [McpServerTool]
    [Description("Returns the tail of the current character's local Ashita chat log file. Returns JSON.")]
    public static string chat_log_tail(
        [Description("Number of recent chat log lines to return. Defaults to 40 and is capped by the addon at 200.")] int lines = 40)
    {
        var endpoint = WithQuery("/chat-log-tail", ("lines", lines.ToString()));
        return ReadEndpoint(endpoint, "chat log tail");
    }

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
