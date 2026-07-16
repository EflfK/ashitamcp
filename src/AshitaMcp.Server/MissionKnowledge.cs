namespace AshitaMcp.Server;

public sealed record MissionGuide(
    string Line,
    string Mission,
    string Slug,
    string SourceName,
    string SourceUrl,
    IReadOnlyList<string> Aliases,
    IReadOnlyList<MissionStep> Steps);

public sealed record MissionStep(
    int Number,
    string Summary,
    string Action,
    string? Entity,
    string? Zone,
    string? Position,
    IReadOnlyList<string> Notes,
    IReadOnlyList<string> UsefulInventory);

public static class MissionKnowledge
{
    public static IReadOnlyList<MissionGuide> Guides { get; } =
    [
        new MissionGuide(
            Line: "Windurst",
            Mission: "Lost for Words",
            Slug: "windurst-2-1-lost-for-words",
            SourceName: "BG Wiki Windurst Mission 2-1",
            SourceUrl: "https://www.bg-wiki.com/ffxi/Windurst_Mission_2-1",
            Aliases:
            [
                "Windurst Mission 2-1",
                "Windurst 2-1",
                "2-1",
            ],
            Steps:
            [
                new MissionStep(
                    Number: 1,
                    Summary: "Confirm the mission is accepted, then speak to the Optistery.",
                    Action: "Speak to",
                    Entity: "Tosuka-Porika",
                    Zone: "Windurst Waters",
                    Position: "Optistery; Home Point #1 is the nearest common reference.",
                    Notes:
                    [
                        "The mission starts from any Windurst gate guard.",
                        "Use this as the default first step when no finer mission-stage signal is available.",
                    ],
                    UsefulInventory: []),
                new MissionStep(
                    Number: 2,
                    Summary: "Reach the correct Horutoto tower.",
                    Action: "Travel to",
                    Entity: "Lily Tower entrance",
                    Zone: "East Sarutabaruta",
                    Position: "J-7",
                    Notes:
                    [
                        "Enter Lily Tower at East Sarutabaruta (J-7) to reach Inner Horutoto Ruins.",
                        "The Inner Horutoto Ruins Survival Guide can also place you in the right tower if already unlocked.",
                    ],
                    UsefulInventory:
                    [
                        "Silent Oil",
                        "Prism Powder",
                    ]),
                new MissionStep(
                    Number: 3,
                    Summary: "Find the deeper Horutoto door cutscene.",
                    Action: "Check",
                    Entity: "Mahogany Door",
                    Zone: "Inner Horutoto Ruins",
                    Position: "Map 2 around G-8; access through the Cracked Wall at G-9.",
                    Notes:
                    [
                        "BG Wiki warns that the area can contain high-level monsters; bring Sneak/Invisible or oils/powders.",
                        "Keep HP high enough to avoid blood aggro risk.",
                    ],
                    UsefulInventory:
                    [
                        "Silent Oil",
                        "Prism Powder",
                    ]),
                new MissionStep(
                    Number: 4,
                    Summary: "Visit the House of the Hero.",
                    Action: "Check",
                    Entity: "House of the Hero door",
                    Zone: "Windurst Walls",
                    Position: "G-3",
                    Notes:
                    [
                        "Check the door for the next cutscene after the Inner Horutoto Ruins cutscene.",
                    ],
                    UsefulInventory: []),
                new MissionStep(
                    Number: 5,
                    Summary: "Return to the Optistery to complete the mission.",
                    Action: "Speak to",
                    Entity: "Tosuka-Porika",
                    Zone: "Windurst Waters",
                    Position: "Optistery; Home Point #1 is the nearest common reference.",
                    Notes:
                    [
                        "Return here after checking the House of the Hero door.",
                    ],
                    UsefulInventory: []),
            ]),
    ];

    public static MissionGuide? Find(string? line, string? mission)
    {
        if (string.IsNullOrWhiteSpace(line) && string.IsNullOrWhiteSpace(mission))
        {
            return null;
        }

        var lineText = Normalize(line);
        var missionText = Normalize(mission);

        return Guides.FirstOrDefault(g =>
            (string.IsNullOrEmpty(lineText) || Normalize(g.Line).Contains(lineText) || lineText.Contains(Normalize(g.Line))) &&
            (string.IsNullOrEmpty(missionText) ||
                Normalize(g.Mission).Contains(missionText) ||
                missionText.Contains(Normalize(g.Mission)) ||
                g.Aliases.Any(a => Normalize(a).Contains(missionText) || missionText.Contains(Normalize(a)))));
    }

    public static MissionGuide? InferCandidate(PlayerSnapshot player)
    {
        if (string.Equals(player.NationName, "Windurst", StringComparison.OrdinalIgnoreCase) && player.Rank == 2)
        {
            return Guides.First(g => g.Slug == "windurst-2-1-lost-for-words");
        }

        return null;
    }

    public static MissionStep ChooseLikelyStep(MissionGuide guide, PlayerSnapshot player, int? requestedStep)
    {
        if (requestedStep is not null)
        {
            return guide.Steps.FirstOrDefault(s => s.Number == requestedStep.Value) ?? guide.Steps[0];
        }

        var zone = player.ZoneName ?? string.Empty;

        var sameZoneStep = guide.Steps
            .Where(s => !string.IsNullOrWhiteSpace(s.Zone))
            .FirstOrDefault(s => zone.Contains(s.Zone!, StringComparison.OrdinalIgnoreCase) ||
                                 s.Zone!.Contains(zone, StringComparison.OrdinalIgnoreCase));

        return sameZoneStep ?? guide.Steps[0];
    }

    public static string Normalize(string? value) =>
        new((value ?? string.Empty)
            .Where(char.IsLetterOrDigit)
            .Select(char.ToLowerInvariant)
            .ToArray());
}
