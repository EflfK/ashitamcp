using System.ComponentModel;
using System.Text.Json;
using ModelContextProtocol.Server;

namespace AshitaMcp.Server;

[McpServerToolType]
public static class MissionTools
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = false,
    };

    [McpServerTool]
    [Description("Lists the mission guides currently built into AshitaMCP. Returns JSON.")]
    public static string mission_guides(
        [Description("Optional search text for mission line, mission name, or alias.")] string? query = null)
    {
        var guides = MissionKnowledge.Guides
            .Where(g => string.IsNullOrWhiteSpace(query) ||
                        MissionKnowledge.Normalize(g.Line).Contains(MissionKnowledge.Normalize(query)) ||
                        MissionKnowledge.Normalize(g.Mission).Contains(MissionKnowledge.Normalize(query)) ||
                        g.Aliases.Any(a => MissionKnowledge.Normalize(a).Contains(MissionKnowledge.Normalize(query))))
            .Select(g => new
            {
                g.Line,
                g.Mission,
                g.Slug,
                g.SourceName,
                g.SourceUrl,
                g.Aliases,
                steps = g.Steps.Count,
            })
            .ToArray();

        return JsonSerializer.Serialize(new
        {
            ok = true,
            query,
            guides,
        }, JsonOptions);
    }

    [McpServerTool]
    [Description("Returns read-only mission context, including passively observed 0x056 mission state, resolved Chains of Promathia mission, player state, key items, and limitations. Returns JSON.")]
    public static string mission_state()
    {
        var read = AshitaBridgeClient.ReadRawEndpoint("/mission-state", "mission state");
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

    [McpServerTool]
    [Description("Suggests a conservative next mission step from read-only game state and a built-in mission guide. Returns JSON.")]
    public static string mission_next_step(
        [Description("Optional mission line, such as Windurst or Rhapsodies of Vana'diel. Strongly recommended when known.")] string? missionLine = null,
        [Description("Optional current mission name, such as Lost for Words. Strongly recommended because AshitaCore does not expose the mission log.")] string? currentMission = null,
        [Description("Optional known guide step number if the player already knows their exact substep.")] int? step = null)
    {
        var stateRead = AshitaBridgeClient.ReadGameState();
        if (!stateRead.Ok || stateRead.Snapshot is null)
        {
            return JsonSerializer.Serialize(new
            {
                ok = false,
                baseUrl = stateRead.BaseUrl,
                error = stateRead.Error,
            }, JsonOptions);
        }

        var player = stateRead.Snapshot.Player;
        var warnings = new List<string>
        {
            "AshitaCore does not expose the current mission log or hidden mission variables through the supported player API used here.",
            "This tool never sends in-game commands, injects packets, feeds input, moves items, or automates gameplay.",
        };

        var guide = MissionKnowledge.Find(missionLine, currentMission);
        var confidence = 0.85;
        var confidenceReason = "Matched the requested mission guide by mission line/name.";

        if (guide is null)
        {
            guide = MissionKnowledge.InferCandidate(player);
            confidence = 0.35;
            confidenceReason = guide is null
                ? "No mission guide matched the request and live AshitaCore state is insufficient to infer one."
                : "Inferred from nation/rank only; confirm the mission name in the in-game mission menu.";
        }

        if (guide is null)
        {
            return JsonSerializer.Serialize(new
            {
                ok = true,
                confidence,
                confidenceReason,
                observed = ObservedPlayer(player),
                nextStep = (object?)null,
                supportedGuides = MissionKnowledge.Guides.Select(g => new { g.Line, g.Mission, g.Slug }),
                warnings,
                missing = new[]
                {
                    "Current mission name",
                    "Current mission substep, if known",
                },
            }, JsonOptions);
        }

        var selectedStep = MissionKnowledge.ChooseLikelyStep(guide, player, step);
        if (step is null)
        {
            warnings.Add("No exact substep was available, so the selected step is based on current zone when possible; otherwise it defaults to the first guide step.");
        }

        var inventoryRead = AshitaBridgeClient.ReadInventory();
        IReadOnlyList<object> usefulInventory = inventoryRead.Ok && inventoryRead.Snapshot is not null
            ? CountUsefulInventory(selectedStep, inventoryRead.Snapshot)
            : Array.Empty<object>();

        if (!inventoryRead.Ok)
        {
            warnings.Add($"Inventory could not be read for useful-item counts: {inventoryRead.Error}");
        }

        return JsonSerializer.Serialize(new
        {
            ok = true,
            confidence,
            confidenceReason,
            observed = ObservedPlayer(player),
            matchedGuide = new
            {
                guide.Line,
                guide.Mission,
                guide.Slug,
                guide.SourceName,
                guide.SourceUrl,
            },
            selectedStep = ToStepResult(selectedStep, usefulInventory),
            route = guide.Steps.Select(s => ToStepResult(s, null)),
            warnings,
        }, JsonOptions);
    }

    private static object ObservedPlayer(PlayerSnapshot player) => new
    {
        player.Character,
        player.NationName,
        player.Rank,
        player.MainJob,
        player.MainJobLevel,
        player.SubJob,
        player.SubJobLevel,
        player.ZoneName,
        player.ZoneId,
        player.Position,
    };

    private static object ToStepResult(MissionStep step, IReadOnlyList<object>? usefulInventory) => new
    {
        step.Number,
        step.Summary,
        step.Action,
        step.Entity,
        step.Zone,
        step.Position,
        step.Notes,
        step.UsefulInventory,
        inventoryCounts = usefulInventory,
    };

    private static IReadOnlyList<object> CountUsefulInventory(MissionStep step, InventorySnapshot snapshot)
    {
        return step.UsefulInventory
            .Select(name => new
            {
                name,
                count = snapshot.Containers
                    .SelectMany(c => c.Items)
                    .Where(i => i.Name.Equals(name, StringComparison.OrdinalIgnoreCase))
                    .Sum(i => i.Count),
            })
            .Cast<object>()
            .ToArray();
    }
}
