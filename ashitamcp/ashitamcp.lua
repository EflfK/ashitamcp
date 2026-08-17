addon.name      = 'ashitamcp';
addon.author    = 'EflfK';
addon.version   = '0.9.0';
addon.desc      = 'Exposes read-only local AshitaCore state endpoints for a local MCP server.';
addon.link      = 'https://github.com/EflfK/ashitamcp';

require('common');

local bit = require('bit');
local chat = require('chat');
local ffi = require('ffi');
local socket = nil;

local bridge = T{
    host = '127.0.0.1',
    port = 19771,
    server = nil,
    clients = T{ },
    enabled = true,
    language = 1,
    inventory_requests = 0,
    state_requests = 0,
    key_item_requests = 0,
    last_inventory_request = nil,
    last_state_request = nil,
    last_key_item_request = nil,
    endpoint_requests = T{ },
    last_endpoint_request = T{ },
    passive_currency = T{
        sparks = nil,
        sparks_observed_at = nil,
        unity_accolades = nil,
        unity_accolades_observed_at = nil,
        entries = T{ },
        last_observed_at = nil,
    },
    passive_key_items = T{
        tables = T{ },
        last_observed_at = nil,
    },
    passive_mission = T{
        current = nil,
        observed_at = nil,
    },
    passive_runic_portals = T{
        mask = nil,
        npc_id = nil,
        npc_index = nil,
        npc_name = nil,
        menu_id = nil,
        observed_at = nil,
    },
    passive_roe = T{
        selected = T{ },
        selected_observed_at = nil,
        limited_time = nil,
        completion_pages = T{ },
        completion_page_observed_at = T{ },
        completion_last_observed_at = nil,
        objectives = T{ },
        events = T{ },
        pending_messages = T{ },
    },
};

-- Packet 0x056 subtype 0xFFFF exposes a linear CoP mission value that falls
-- near, but does not always equal, the mission DAT id. Resolve it to the
-- greatest known DAT id not exceeding the observed value. Mission names and
-- ids are factual client data; the packet layout is documented by Windower's
-- read-only packet field definitions.
local cop_missions = {
    { id = 101, name = 'Ancient Flames Beckon' },
    { id = 110, name = 'The Rites of Life' },
    { id = 118, name = 'Below the Arks' },
    { id = 128, name = 'The Mothercrystals' },
    { id = 137, name = 'The Isle of Forgotten Saints' },
    { id = 138, name = 'An Invitation West' },
    { id = 218, name = 'The Lost City' },
    { id = 228, name = 'Distant Beliefs' },
    { id = 238, name = 'An Eternal Melody' },
    { id = 248, name = 'Ancient Vows' },
    { id = 257, name = 'A Transient Dream' },
    { id = 258, name = 'The Call of the Wyrmking' },
    { id = 318, name = 'A Vessel Without a Captain' },
    { id = 325, name = 'The Road Forks' },
    { id = 330, name = 'Emerald Waters' },
    { id = 331, name = 'Vicissitudes' },
    { id = 335, name = 'Descendants of a Line Lost' },
    { id = 339, name = 'Louverance' },
    { id = 340, name = 'Memories of a Maiden' },
    { id = 341, name = 'Comedy of Errors, Act I' },
    { id = 345, name = 'Comedy of Errors, Act II' },
    { id = 349, name = 'Exit Stage Left' },
    { id = 350, name = 'Tending Aged Wounds' },
    { id = 358, name = 'Darkness Named' },
    { id = 367, name = 'The Cradles of Children Lost' },
    { id = 368, name = 'Sheltering Doubt' },
    { id = 418, name = 'The Savage' },
    { id = 428, name = 'The Secrets of Worship' },
    { id = 438, name = 'Slanderous Utterings' },
    { id = 447, name = 'The Return Home' },
    { id = 448, name = 'The Enduring Tumult of War' },
    { id = 518, name = 'Desires of Emptiness' },
    { id = 530, name = 'Three Paths' },
    { id = 540, name = 'Past Sins' },
    { id = 542, name = 'Southern Legend' },
    { id = 543, name = 'Partners Without Fame' },
    { id = 546, name = 'A Century of Hardship' },
    { id = 549, name = 'Departures' },
    { id = 550, name = 'The Pursuit of Paradise' },
    { id = 552, name = 'Spiral' },
    { id = 553, name = 'Branded' },
    { id = 556, name = 'Pride and Honor' },
    { id = 559, name = 'And the Compass Guides' },
    { id = 560, name = 'Where Messengers Gather' },
    { id = 562, name = 'Entanglement' },
    { id = 564, name = 'Head Wind' },
    { id = 568, name = 'Flames for the Dead' },
    { id = 577, name = 'Echoes of Time' },
    { id = 578, name = 'For Whom the Verse Is Sung' },
    { id = 618, name = 'A Place to Return' },
    { id = 628, name = 'More Questions Than Answers' },
    { id = 638, name = 'One to Be Feared' },
    { id = 647, name = 'In the Light of the Crystal' },
    { id = 648, name = 'Chains and Bonds' },
    { id = 718, name = 'Flames in the Darkness' },
    { id = 728, name = 'Fire in the Eyes of Men' },
    { id = 738, name = 'Calm Before the Storm' },
    { id = 748, name = 'The Warrior\'s Path' },
    { id = 758, name = 'Emptiness Bleeds' },
    { id = 800, name = 'Garden of Antiquity' },
    { id = 818, name = 'A Fate Decided' },
    { id = 828, name = 'When Angels Fall' },
    { id = 840, name = 'Dawn' },
    { id = 850, name = 'The Last Verse' },
};

local containers = {
    { id = 0, name = 'Inventory' },
    { id = 1, name = 'Safe' },
    { id = 2, name = 'Storage' },
    { id = 3, name = 'Temporary' },
    { id = 4, name = 'Locker' },
    { id = 5, name = 'Satchel' },
    { id = 6, name = 'Sack' },
    { id = 7, name = 'Case' },
    { id = 8, name = 'Wardrobe' },
    { id = 9, name = 'Safe 2' },
    { id = 10, name = 'Wardrobe 2' },
    { id = 11, name = 'Wardrobe 3' },
    { id = 12, name = 'Wardrobe 4' },
    { id = 13, name = 'Wardrobe 5' },
    { id = 14, name = 'Wardrobe 6' },
    { id = 15, name = 'Wardrobe 7' },
    { id = 16, name = 'Wardrobe 8' },
};

local nation_names = {
    [0] = 'San d\'Oria',
    [1] = 'Bastok',
    [2] = 'Windurst',
};

local job_names = {
    [0] = 'NONE',
    [1] = 'WAR',
    [2] = 'MNK',
    [3] = 'WHM',
    [4] = 'BLM',
    [5] = 'RDM',
    [6] = 'THF',
    [7] = 'PLD',
    [8] = 'DRK',
    [9] = 'BST',
    [10] = 'BRD',
    [11] = 'RNG',
    [12] = 'SAM',
    [13] = 'NIN',
    [14] = 'DRG',
    [15] = 'SMN',
    [16] = 'BLU',
    [17] = 'COR',
    [18] = 'PUP',
    [19] = 'DNC',
    [20] = 'SCH',
    [21] = 'GEO',
    [22] = 'RUN',
};

-- Home Point registration bits as presented by the retail client. The order of
-- indexes within a zone is the displayed Home Point number for that zone.
local home_point_groups = {
    { zone = 230, name = 'Southern San d\'Oria', indexes = { 0, 1, 2, 97 } },
    { zone = 231, name = 'Northern San d\'Oria', indexes = { 3, 4, 5, 98 } },
    { zone = 232, name = 'Port San d\'Oria', indexes = { 6, 7, 8 } },
    { zone = 234, name = 'Bastok Mines', indexes = { 9, 10, 99 } },
    { zone = 235, name = 'Bastok Markets', indexes = { 11, 12, 13, 100 } },
    { zone = 236, name = 'Port Bastok', indexes = { 14, 15, 101 } },
    { zone = 237, name = 'Metalworks', indexes = { 16, 102 } },
    { zone = 238, name = 'Windurst Waters', indexes = { 17, 18, 103, 118 } },
    { zone = 239, name = 'Windurst Walls', indexes = { 19, 20, 21 } },
    { zone = 240, name = 'Port Windurst', indexes = { 22, 23, 24 } },
    { zone = 241, name = 'Windurst Woods', indexes = { 25, 26, 27, 28, 119 } },
    { zone = 243, name = 'Ru\'Lude Gardens', indexes = { 29, 30, 31 } },
    { zone = 244, name = 'Upper Jeuno', indexes = { 32, 33, 34 } },
    { zone = 245, name = 'Lower Jeuno', indexes = { 35, 36 } },
    { zone = 246, name = 'Port Jeuno', indexes = { 37, 38 } },
    { zone = 250, name = 'Kazham', indexes = { 39 } },
    { zone = 249, name = 'Mhaura', indexes = { 40 } },
    { zone = 252, name = 'Norg', indexes = { 41, 104 } },
    { zone = 247, name = 'Rabao', indexes = { 42, 105 } },
    { zone = 248, name = 'Selbina', indexes = { 43 } },
    { zone = 256, name = 'Western Adoulin', indexes = { 44, 109 } },
    { zone = 257, name = 'Eastern Adoulin', indexes = { 45, 110 } },
    { zone = 261, name = 'Ceizak Battlegrounds', indexes = { 46 } },
    { zone = 262, name = 'Foret de Hennetiel', indexes = { 47 } },
    { zone = 265, name = 'Morimar Basalt Fields', indexes = { 48 } },
    { zone = 263, name = 'Yorcia Weald', indexes = { 49 } },
    { zone = 266, name = 'Marjami Ravine', indexes = { 50 } },
    { zone = 267, name = 'Kamihr Drifts', indexes = { 51 } },
    { zone = 142, name = 'Yughott Grotto', indexes = { 52 } },
    { zone = 143, name = 'Palborough Mines', indexes = { 53 } },
    { zone = 145, name = 'Giddeus', indexes = { 54 } },
    { zone = 204, name = 'Fei\'Yin', indexes = { 55, 94 } },
    { zone = 208, name = 'Quicksand Caves', indexes = { 56, 96 } },
    { zone = 160, name = 'Den of Rancor', indexes = { 57, 93 } },
    { zone = 162, name = 'Castle Zvahl Keep', indexes = { 58 } },
    { zone = 130, name = 'Ru\'Aun Gardens', indexes = { 59, 60, 61, 62, 63 } },
    { zone = 26, name = 'Tavnazian Safehold', indexes = { 64, 120, 121 } },
    { zone = 50, name = 'Aht Urhgan Whitegate', indexes = { 65, 106, 107, 108 } },
    { zone = 53, name = 'Nashmau', indexes = { 66 } },
    { zone = 80, name = 'Southern San d\'Oria [S]', indexes = { 68 } },
    { zone = 87, name = 'Bastok Markets [S]', indexes = { 69 } },
    { zone = 94, name = 'Windurst Waters [S]', indexes = { 70 } },
    { zone = 158, name = 'Upper Delkfutt\'s Tower', indexes = { 71 } },
    { zone = 178, name = 'The Shrine of Ru\'Avitau', indexes = { 72 } },
    { zone = 29, name = 'Riverne - Site #B01', indexes = { 73 } },
    { zone = 52, name = 'Bhaflau Thickets', indexes = { 74 } },
    { zone = 79, name = 'Caedarva Mire', indexes = { 75 } },
    { zone = 5, name = 'Uleguerand Range', indexes = { 76, 77, 78, 79, 80 } },
    { zone = 7, name = 'Attohwa Chasm', indexes = { 81 } },
    { zone = 9, name = 'Pso\'Xja', indexes = { 82 } },
    { zone = 12, name = 'Newton Movalpolos', indexes = { 83 } },
    { zone = 30, name = 'Riverne - Site #A01', indexes = { 84 } },
    { zone = 33, name = 'Al\'Taieu', indexes = { 85, 86, 87 } },
    { zone = 34, name = 'Grand Palace of Hu\'Xzoi', indexes = { 88 } },
    { zone = 35, name = 'The Garden of Ru\'Hmet', indexes = { 89 } },
    { zone = 61, name = 'Mount Zhayolm', indexes = { 90 } },
    { zone = 113, name = 'Cape Teriggan', indexes = { 91 } },
    { zone = 153, name = 'The Boyahda Tree', indexes = { 92 } },
    { zone = 205, name = 'Ifrit\'s Cauldron', indexes = { 95 } },
    { zone = 137, name = 'Xarcabard [S]', indexes = { 111 } },
    { zone = 281, name = 'Leafallia', indexes = { 112 } },
    { zone = 155, name = 'Castle Zvahl Keep [S]', indexes = { 113 } },
    { zone = 126, name = 'Qufim Island', indexes = { 114 } },
    { zone = 169, name = 'Toraimarai Canal', indexes = { 115 } },
    { zone = 276, name = 'Ra\'Kaznar Inner Court', indexes = { 116 } },
    { zone = 25, name = 'Misareaux Coast', indexes = { 117 } },
};

local home_points_by_index = { };
for _, group in ipairs(home_point_groups) do
    for number, index in ipairs(group.indexes) do
        home_points_by_index[index] = {
            index = index,
            number = number,
            zone = group.zone,
            zone_name = group.name,
        };
    end
end

-- Runic Portal registration bits passed to the normal Chamber of Passage
-- menu. Bit 0 is unused; the six staging points occupy bits 1 through 6.
local runic_portals = {
    { index = 1, mask = 0x02, name = 'Azouph Isle Staging Point' },
    { index = 2, mask = 0x04, name = 'Dvucca Isle Staging Point' },
    { index = 3, mask = 0x08, name = 'Mamool Ja Staging Point' },
    { index = 4, mask = 0x10, name = 'Halvung Staging Point' },
    { index = 5, mask = 0x20, name = 'Ilrusi Atoll Staging Point' },
    { index = 6, mask = 0x40, name = 'Nyzul Isle Staging Point' },
};

-- Survival Guide registration bits occupy bytes 16-31 of AshitaCore's
-- 64-byte HomepointMasks block. The destination index is the order used by
-- the Survival Guide menu; unlock_bit is the bit position within that slice.
local survival_guides = {
    { index = 0, unlock_bit = 24, zone = 231 },
    { index = 1, unlock_bit = 25, zone = 234 },
    { index = 2, unlock_bit = 26, zone = 240 },
    { index = 3, unlock_bit = 27, zone = 243 },
    { index = 4, unlock_bit = 83, zone = 26 },
    { index = 5, unlock_bit = 84, zone = 50 },
    { index = 6, unlock_bit = 0, zone = 100 },
    { index = 7, unlock_bit = 34, zone = 141 },
    { index = 8, unlock_bit = 19, zone = 167 },
    { index = 9, unlock_bit = 41, zone = 190 },
    { index = 10, unlock_bit = 28, zone = 102 },
    { index = 11, unlock_bit = 1, zone = 103 },
    { index = 12, unlock_bit = 30, zone = 108 },
    { index = 13, unlock_bit = 44, zone = 193 },
    { index = 14, unlock_bit = 45, zone = 196 },
    { index = 15, unlock_bit = 55, zone = 2 },
    { index = 16, unlock_bit = 2, zone = 104 },
    { index = 17, unlock_bit = 29, zone = 105 },
    { index = 18, unlock_bit = 36, zone = 149 },
    { index = 19, unlock_bit = 21, zone = 195 },
    { index = 20, unlock_bit = 3, zone = 106 },
    { index = 21, unlock_bit = 96, zone = 172 },
    { index = 22, unlock_bit = 50, zone = 173 },
    { index = 23, unlock_bit = 42, zone = 191 },
    { index = 24, unlock_bit = 4, zone = 109 },
    { index = 25, unlock_bit = 31, zone = 110 },
    { index = 26, unlock_bit = 35, zone = 147 },
    { index = 27, unlock_bit = 22, zone = 197 },
    { index = 28, unlock_bit = 5, zone = 115 },
    { index = 29, unlock_bit = 20, zone = 169 },
    { index = 30, unlock_bit = 43, zone = 192 },
    { index = 31, unlock_bit = 56, zone = 4 },
    { index = 32, unlock_bit = 32, zone = 117 },
    { index = 33, unlock_bit = 6, zone = 118 },
    { index = 34, unlock_bit = 46, zone = 198 },
    { index = 35, unlock_bit = 54, zone = 213 },
    { index = 36, unlock_bit = 10, zone = 119 },
    { index = 37, unlock_bit = 33, zone = 120 },
    { index = 38, unlock_bit = 37, zone = 151 },
    { index = 39, unlock_bit = 23, zone = 200 },
    { index = 40, unlock_bit = 7, zone = 111 },
    { index = 41, unlock_bit = 39, zone = 166 },
    { index = 42, unlock_bit = 8, zone = 112 },
    { index = 43, unlock_bit = 38, zone = 161 },
    { index = 44, unlock_bit = 9, zone = 126 },
    { index = 45, unlock_bit = 92, zone = 127 },
    { index = 46, unlock_bit = 40, zone = 184 },
    { index = 47, unlock_bit = 11, zone = 121 },
    { index = 48, unlock_bit = 47, zone = 122 },
    { index = 49, unlock_bit = 93, zone = 154 },
    { index = 50, unlock_bit = 12, zone = 114 },
    { index = 51, unlock_bit = 48, zone = 125 },
    { index = 52, unlock_bit = 82, zone = 247 },
    { index = 53, unlock_bit = 13, zone = 113 },
    { index = 54, unlock_bit = 94, zone = 128 },
    { index = 55, unlock_bit = 51, zone = 174 },
    { index = 56, unlock_bit = 53, zone = 212 },
    { index = 57, unlock_bit = 14, zone = 123 },
    { index = 58, unlock_bit = 52, zone = 176 },
    { index = 59, unlock_bit = 80, zone = 250 },
    { index = 60, unlock_bit = 81, zone = 252 },
    { index = 61, unlock_bit = 15, zone = 124 },
    { index = 62, unlock_bit = 49, zone = 159 },
    { index = 63, unlock_bit = 95, zone = 205 },
    { index = 64, unlock_bit = 17, zone = 130 },
    { index = 65, unlock_bit = 18, zone = 11 },
    { index = 66, unlock_bit = 16, zone = 24 },
    { index = 67, unlock_bit = 57, zone = 25 },
    { index = 68, unlock_bit = 58, zone = 27 },
    { index = 69, unlock_bit = 59, zone = 28 },
    { index = 70, unlock_bit = 60, zone = 51 },
    { index = 71, unlock_bit = 61, zone = 65 },
    { index = 72, unlock_bit = 62, zone = 68 },
    { index = 73, unlock_bit = 91, zone = 62 },
    { index = 74, unlock_bit = 85, zone = 53 },
    { index = 75, unlock_bit = 90, zone = 54 },
    { index = 76, unlock_bit = 89, zone = 79 },
    { index = 77, unlock_bit = 86, zone = 80 },
    { index = 78, unlock_bit = 63, zone = 81 },
    { index = 79, unlock_bit = 64, zone = 82 },
    { index = 80, unlock_bit = 66, zone = 84 },
    { index = 81, unlock_bit = 79, zone = 175 },
    { index = 83, unlock_bit = 67, zone = 88 },
    { index = 84, unlock_bit = 68, zone = 89 },
    { index = 85, unlock_bit = 65, zone = 83 },
    { index = 86, unlock_bit = 69, zone = 90 },
    { index = 87, unlock_bit = 70, zone = 91 },
    { index = 88, unlock_bit = 78, zone = 171 },
    { index = 89, unlock_bit = 88, zone = 94 },
    { index = 90, unlock_bit = 71, zone = 95 },
    { index = 91, unlock_bit = 72, zone = 96 },
    { index = 92, unlock_bit = 73, zone = 97 },
    { index = 93, unlock_bit = 74, zone = 98 },
    { index = 94, unlock_bit = 77, zone = 164 },
    { index = 95, unlock_bit = 75, zone = 136 },
    { index = 96, unlock_bit = 76, zone = 138 },
    { index = 97, unlock_bit = 97, zone = 257 },
};

local survival_guides_by_unlock_bit = { };
for _, entry in ipairs(survival_guides) do
    survival_guides_by_unlock_bit[entry.unlock_bit] = entry;
end

local default_key_item_names = {
    'Rhapsody in White',
    'Rhapsody in Umber',
    'Rhapsody in Azure',
    'Rhapsody in Crimson',
    'Rhapsody in Emerald',
    'Rhapsody in Mauve',
    'Rhapsody in Fuchsia',
    'Rhapsody in Puce',
    'Rhapsody in Ochre',
    'Rhapsody in Golden',
    'Rhapsody in Copper',
    'Rhapsody in Silver',
    'Rhapsody in Cerulean',
    'Windurst Trust permit',
    'San d\'Oria Trust permit',
    'Bastok Trust permit',
    'Chocobo license',
    'Trainer\'s whistle',
    'Airship pass',
    'Airship pass for Kazham',
    'Boarding permit',
    'Tenshodo Member\'s Card',
    'Pioneers\' badge',
};

local default_known_spells = {
    'Sneak',
    'Invisible',
    'Warp',
    'Trust: Kupipi',
    'Trust: Shantotto',
};

local default_known_abilities = {
    'Provoke',
    'Steal',
    'Divine Seal',
    'Chainspell',
    'Manafont',
};

local equipment_slots = {
    { id = 0, name = 'Main' },
    { id = 1, name = 'Sub' },
    { id = 2, name = 'Range' },
    { id = 3, name = 'Ammo' },
    { id = 4, name = 'Head' },
    { id = 5, name = 'Body' },
    { id = 6, name = 'Hands' },
    { id = 7, name = 'Legs' },
    { id = 8, name = 'Feet' },
    { id = 9, name = 'Neck' },
    { id = 10, name = 'Waist' },
    { id = 11, name = 'Ear1' },
    { id = 12, name = 'Ear2' },
    { id = 13, name = 'Ring1' },
    { id = 14, name = 'Ring2' },
    { id = 15, name = 'Back' },
};

local currency_item_name_fragments = {
    'seal',
    'voucher',
    'beastcoin',
    'byne',
    'jadeshell',
    'bronzepiece',
    'silverpiece',
    'alexandrite',
    'h-p bayld',
    'pluton',
    'beitetsu',
    'riftborn boulder',
};

local function log_info(message)
    print(chat.header(addon.name):append(chat.message(message)));
end

local function log_error(message)
    print(chat.header(addon.name):append(chat.error(message)));
end

local function safe_read(reader, default)
    local ok, value = pcall(reader);
    if (ok and value ~= nil) then
        return value;
    end

    return default;
end

local function clean_string(value)
    if (value == nil) then
        return '';
    end

    return tostring(value):gsub('%z', ''):trim();
end

local function json_escape(value)
    value = tostring(value);
    value = value:gsub('\\', '\\\\');
    value = value:gsub('"', '\\"');
    value = value:gsub('\b', '\\b');
    value = value:gsub('\f', '\\f');
    value = value:gsub('\n', '\\n');
    value = value:gsub('\r', '\\r');
    value = value:gsub('\t', '\\t');
    return value;
end

local function json_value(value)
    if (value == nil) then
        return 'null';
    end

    local value_type = type(value);
    if (value_type == 'number') then
        return tostring(value);
    end

    if (value_type == 'boolean') then
        return value and 'true' or 'false';
    end

    return ('"%s"'):fmt(json_escape(value));
end

local function append_json_field(fields, name, value)
    table.insert(fields, ('"%s":%s'):fmt(name, json_value(value)));
end

local function append_json_raw_field(fields, name, value)
    table.insert(fields, ('"%s":%s'):fmt(name, value));
end

local function json_array(values)
    return ('[%s]'):fmt(table.concat(values, ','));
end

local function json_string_array(values)
    local escaped = { };
    for _, value in ipairs(values) do
        table.insert(escaped, json_value(value));
    end

    return json_array(escaped);
end

local function url_decode(value)
    if (value == nil) then
        return '';
    end

    value = tostring(value):gsub('+', ' ');
    value = value:gsub('%%(%x%x)', function (hex)
        return string.char(tonumber(hex, 16));
    end);
    return value;
end

local function parse_query(query)
    local params = { };
    if (query == nil or #query == 0) then
        return params;
    end

    for part in query:gmatch('[^&]+') do
        local key, value = part:match('^([^=]*)=?(.*)$');
        key = url_decode(key):lower();
        value = url_decode(value);
        if (#key > 0) then
            params[key] = value;
        end
    end

    return params;
end

local function split_names(value)
    local names = { };
    if (value == nil or #value == 0) then
        return names;
    end

    for part in value:gmatch('[^,|]+') do
        local name = clean_string(part);
        if (#name > 0) then
            table.insert(names, name);
        end
    end

    return names;
end

local function truthy(value)
    return value == true or value == 1;
end

local function bounded_number(value, default, min, max)
    local numeric = tonumber(value);
    if (numeric == nil) then
        numeric = default;
    end

    numeric = math.floor(numeric);
    if (numeric < min) then
        return min;
    end

    if (numeric > max) then
        return max;
    end

    return numeric;
end

local function query_bool(value, default)
    if (value == nil or value == '') then
        return default;
    end

    value = tostring(value):lower();
    if (value == '1' or value == 'true' or value == 'yes' or value == 'on') then
        return true;
    end

    if (value == '0' or value == 'false' or value == 'no' or value == 'off') then
        return false;
    end

    return default;
end

local function track_endpoint(name)
    bridge.endpoint_requests[name] = (bridge.endpoint_requests[name] or 0) + 1;
    bridge.last_endpoint_request[name] = os.date('%Y-%m-%d %H:%M:%S');
end

local function endpoint_requests_json()
    local fields = { };
    for name, count in pairs(bridge.endpoint_requests) do
        append_json_field(fields, name, count);
    end

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function last_endpoint_requests_json()
    local fields = { };
    for name, timestamp in pairs(bridge.last_endpoint_request) do
        append_json_field(fields, name, timestamp);
    end

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function endpoint_request_total()
    local count = 0;
    for _, value in pairs(bridge.endpoint_requests) do
        count = count + value;
    end

    return count;
end

local function resource_name(resource)
    if (resource == nil or resource.Name == nil) then
        return '';
    end

    if (type(resource.Name) == 'string') then
        return clean_string(resource.Name);
    end

    return clean_string(resource.Name[bridge.language] or resource.Name[1] or resource.Name[0] or '');
end

local function resource_string(resources, table_name, id)
    if (id == nil) then
        return '';
    end

    return clean_string(safe_read(function () return resources:GetString(table_name, id); end, ''));
end

local resource_type_aliases = {
    item = 'item',
    items = 'item',
    spell = 'spell',
    spells = 'spell',
    ability = 'ability',
    abilities = 'ability',
    ['job-ability'] = 'ability',
    ['job-abilities'] = 'ability',
    buff = 'status',
    buffs = 'status',
    status = 'status',
    statuses = 'status',
    effect = 'status',
    effects = 'status',
    zone = 'zone',
    zones = 'zone',
    ['key-item'] = 'key_item',
    ['key-items'] = 'key_item',
    keyitem = 'key_item',
    keyitems = 'key_item',
};

local resource_string_tables = {
    status = 'buffs.names',
    zone = 'zones.names',
    key_item = 'keyitems.names',
};

local resource_default_scan_max = {
    item = 8192,
    spell = 1024,
    ability = 1024,
    status = 1024,
    zone = 4096,
    key_item = 4096,
};

local resource_scan_max = {
    item = 65535,
    spell = 1024,
    ability = 1024,
    status = 1024,
    zone = 4096,
    key_item = 4096,
};

local function normalize_resource_type(value)
    local key = clean_string(value):lower():gsub('_', '-'):gsub('%s+', '-');
    return resource_type_aliases[key];
end

local function supported_resource_types_json()
    return json_string_array({
        'item',
        'spell',
        'ability',
        'status',
        'zone',
        'key_item',
    });
end

local function resource_id_from_object(resource_type, object, fallback)
    if (object == nil) then
        return fallback;
    end

    if (resource_type == 'spell') then
        return safe_read(function () return object.Index; end, safe_read(function () return object.Id; end, fallback));
    end

    return safe_read(function () return object.Id; end, safe_read(function () return object.Index; end, fallback));
end

local function get_resource_by_id(resources, resource_type, id)
    if (id == nil) then
        return nil;
    end

    if (resource_type == 'item') then
        return safe_read(function () return resources:GetItemById(id); end, nil);
    end

    if (resource_type == 'spell') then
        return safe_read(function () return resources:GetSpellById(id); end, nil);
    end

    if (resource_type == 'ability') then
        return safe_read(function () return resources:GetAbilityById(id); end, nil);
    end

    local table_name = resource_string_tables[resource_type];
    if (table_name ~= nil) then
        local name = resource_string(resources, table_name, id);
        if (#name > 0) then
            return name;
        end
    end

    return nil;
end

local function get_resource_by_name(resources, resource_type, name)
    if (name == nil or #name == 0) then
        return nil;
    end

    if (resource_type == 'item') then
        return safe_read(function () return resources:GetItemByName(name, 0); end, nil) or safe_read(function () return resources:GetItemByName(name); end, nil);
    end

    if (resource_type == 'spell') then
        return safe_read(function () return resources:GetSpellByName(name, 0); end, nil);
    end

    if (resource_type == 'ability') then
        return safe_read(function () return resources:GetAbilityByName(name, 0); end, nil);
    end

    local table_name = resource_string_tables[resource_type];
    if (table_name ~= nil) then
        local id = safe_read(function () return resources:GetString(table_name, name, 2); end, nil);
        id = tonumber(id);
        if (id ~= nil) then
            id = math.floor(id);
            local resolved_name = resource_string(resources, table_name, id);
            if (#resolved_name > 0) then
                return { Id = id, Name = resolved_name };
            end
        end
    end

    return nil;
end

local function resource_match_name(resources, resource_type, object, fallback_id)
    if (type(object) == 'string') then
        return clean_string(object);
    end

    if (object ~= nil) then
        return resource_name(object);
    end

    local table_name = resource_string_tables[resource_type];
    if (table_name ~= nil) then
        return resource_string(resources, table_name, fallback_id);
    end

    return '';
end

local function resource_match_json(resources, resource_type, object, fallback_id)
    local id = resource_id_from_object(resource_type, object, fallback_id);
    local name = resource_match_name(resources, resource_type, object, id);

    if (id == nil or #name == 0) then
        return nil, nil;
    end

    local fields = { };
    append_json_field(fields, 'type', resource_type);
    append_json_field(fields, 'id', id);
    append_json_field(fields, 'name', name);

    if (resource_type == 'item' and type(object) ~= 'string') then
        append_json_field(fields, 'resourceId', safe_read(function () return object.ResourceId; end, nil));
        append_json_field(fields, 'flags', safe_read(function () return object.Flags; end, nil));
        append_json_field(fields, 'stackSize', safe_read(function () return object.StackSize; end, nil));
        append_json_field(fields, 'category', safe_read(function () return object.Type; end, nil));
        append_json_field(fields, 'level', safe_read(function () return object.Level; end, nil));
        append_json_field(fields, 'itemLevel', safe_read(function () return object.ItemLevel; end, nil));
    elseif (resource_type == 'spell' and type(object) ~= 'string') then
        append_json_field(fields, 'resourceId', safe_read(function () return object.Id; end, nil));
        append_json_field(fields, 'mpCost', safe_read(function () return object.ManaCost; end, safe_read(function () return object.MpCost; end, nil)));
        append_json_field(fields, 'castTime', safe_read(function () return object.CastTime; end, nil));
        append_json_field(fields, 'recastDelay', safe_read(function () return object.RecastDelay; end, nil));
        append_json_field(fields, 'element', safe_read(function () return object.Element; end, nil));
        append_json_field(fields, 'skill', safe_read(function () return object.Skill; end, nil));
        append_json_field(fields, 'targets', safe_read(function () return object.Targets; end, nil));
    elseif (resource_type == 'ability' and type(object) ~= 'string') then
        append_json_field(fields, 'recastTimerId', safe_read(function () return object.RecastTimerId; end, nil));
        append_json_field(fields, 'recastTime', safe_read(function () return object.RecastTime; end, nil));
        append_json_field(fields, 'category', safe_read(function () return object.Type; end, nil));
        append_json_field(fields, 'targets', safe_read(function () return object.Targets; end, nil));
    end

    return ('{%s}'):fmt(table.concat(fields, ',')), id;
end

local function append_resource_match(matches, seen, resources, resource_type, object, fallback_id)
    local json, id = resource_match_json(resources, resource_type, object, fallback_id);
    if (json == nil or id == nil) then
        return;
    end

    local key = tostring(id);
    if (seen[key]) then
        return;
    end

    seen[key] = true;
    table.insert(matches, json);
end

local function get_character_name()
    local party = AshitaCore:GetMemoryManager():GetParty();
    return clean_string(safe_read(function () return party:GetMemberName(0); end, ''));
end

local function resource_lookup_query_json(id, name, limit, scan_max, scanned)
    local fields = { };
    append_json_field(fields, 'id', id);
    append_json_field(fields, 'name', name);
    append_json_field(fields, 'limit', limit);
    append_json_field(fields, 'scanMax', scan_max);
    append_json_field(fields, 'scanned', scanned);
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function resource_lookup_json(params)
    track_endpoint('resourceLookup');

    local resource_type = normalize_resource_type(params.type or params.kind or params.resourcetype);
    if (resource_type == nil) then
        local fields = { };
        append_json_field(fields, 'ok', false);
        append_json_field(fields, 'error', 'Resource type is required. Supported types: item, spell, ability, status, zone, key_item.');
        append_json_raw_field(fields, 'supportedTypes', supported_resource_types_json());
        return ('{%s}'):fmt(table.concat(fields, ','));
    end

    local query = clean_string(params.query);
    local id = tonumber(params.id);
    local name = clean_string(params.name);
    if (id == nil and #query > 0 and tonumber(query) ~= nil) then
        id = tonumber(query);
    elseif (#name == 0 and #query > 0) then
        name = query;
    end

    if (id ~= nil) then
        id = math.floor(id);
    end

    if (id == nil and #name < 2) then
        local fields = { };
        append_json_field(fields, 'ok', false);
        append_json_field(fields, 'error', 'Provide a numeric id or a name/query of at least 2 characters.');
        append_json_field(fields, 'type', resource_type);
        return ('{%s}'):fmt(table.concat(fields, ','));
    end

    local limit = bounded_number(params.limit, 10, 1, 50);
    local scan_max = bounded_number(params.scanmax, resource_default_scan_max[resource_type] or 0, 0, resource_scan_max[resource_type] or 0);
    local resources = AshitaCore:GetResourceManager();
    local matches = { };
    local seen = { };
    local scanned = 0;

    if (id ~= nil) then
        append_resource_match(matches, seen, resources, resource_type, get_resource_by_id(resources, resource_type, id), id);
    else
        local exact = get_resource_by_name(resources, resource_type, name);
        if (exact ~= nil) then
            append_resource_match(matches, seen, resources, resource_type, exact, nil);
        end

        local query_lower = name:lower();
        for scan_id = 0, scan_max, 1 do
            if (#matches >= limit) then
                break;
            end

            local object = get_resource_by_id(resources, resource_type, scan_id);
            local match_name = resource_match_name(resources, resource_type, object, scan_id);
            scanned = scan_id;

            if (#match_name > 0 and match_name:lower():find(query_lower, 1, true) ~= nil) then
                append_resource_match(matches, seen, resources, resource_type, object, scan_id);
            end
        end
    end

    local fields = { };
    append_json_field(fields, 'ok', true);
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'type', resource_type);
    append_json_raw_field(fields, 'query', resource_lookup_query_json(id, name, limit, scan_max, scanned));
    append_json_field(fields, 'resolved', #matches > 0);
    append_json_field(fields, 'count', #matches);
    append_json_raw_field(fields, 'matches', json_array(matches));

    if (#matches == 0) then
        append_json_field(fields, 'warning', 'No matching local Ashita resource was found.');
    end

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function seconds_from_recast_timer(timer)
    if (timer == nil or timer <= 0) then
        return 0;
    end

    return math.floor(timer / 60);
end

local function recast_display(timer)
    local seconds = seconds_from_recast_timer(timer);
    local hours = math.floor(seconds / 3600);
    local minutes = math.floor((seconds % 3600) / 60);
    local remaining_seconds = seconds % 60;

    return ('%02d:%02d:%02d'):fmt(hours, minutes, remaining_seconds);
end

local function position_json_for_entity(entity, index)
    local fields = { };
    append_json_field(fields, 'x', safe_read(function () return entity:GetLocalPositionX(index); end, nil));
    append_json_field(fields, 'y', safe_read(function () return entity:GetLocalPositionY(index); end, nil));
    append_json_field(fields, 'z', safe_read(function () return entity:GetLocalPositionZ(index); end, nil));
    append_json_field(fields, 'yaw', safe_read(function () return entity:GetLocalPositionYaw(index); end, nil));
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function entity_distance(entity, index)
    local raw_distance = safe_read(function () return entity:GetDistance(index); end, nil);
    if (raw_distance == nil or raw_distance < 0) then
        return nil;
    end

    return math.sqrt(raw_distance);
end

local function entity_json(entity, index, include_position)
    if (index == nil or index <= 0) then
        return 'null';
    end

    local name = clean_string(safe_read(function () return entity:GetName(index); end, ''));
    local server_id = safe_read(function () return entity:GetServerId(index); end, nil);
    local fields = { };

    append_json_field(fields, 'targetIndex', index);
    append_json_field(fields, 'serverId', server_id);
    append_json_field(fields, 'name', name);
    append_json_field(fields, 'distance', entity_distance(entity, index));
    append_json_field(fields, 'heading', safe_read(function () return entity:GetHeading(index); end, nil));
    append_json_field(fields, 'movementSpeed', safe_read(function () return entity:GetMovementSpeed(index); end, nil));
    append_json_field(fields, 'hpPercent', safe_read(function () return entity:GetHPPercent(index); end, nil));
    append_json_field(fields, 'status', safe_read(function () return entity:GetStatus(index); end, nil));
    append_json_field(fields, 'type', safe_read(function () return entity:GetType(index); end, nil));
    append_json_field(fields, 'race', safe_read(function () return entity:GetRace(index); end, nil));
    append_json_field(fields, 'zoneId', safe_read(function () return entity:GetZoneId(index); end, nil));
    append_json_field(fields, 'claimStatus', safe_read(function () return entity:GetClaimStatus(index); end, nil));
    append_json_field(fields, 'spawnFlags', safe_read(function () return entity:GetSpawnFlags(index); end, nil));
    append_json_field(fields, 'renderFlags0', safe_read(function () return entity:GetRenderFlags0(index); end, nil));

    if (include_position) then
        append_json_raw_field(fields, 'position', position_json_for_entity(entity, index));
    end

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function has_visible_render_flag(entity, index)
    local flags = safe_read(function () return entity:GetRenderFlags0(index); end, 0);
    return bit.band(flags, 0x200) == 0x200;
end

local function close_client(index)
    local client = bridge.clients[index];
    if (client ~= nil and client.sock ~= nil) then
        pcall(function () client.sock:close(); end);
    end

    bridge.clients:remove(index);
end

local function close_server()
    for i = #bridge.clients, 1, -1 do
        close_client(i);
    end

    if (bridge.server ~= nil) then
        pcall(function () bridge.server:close(); end);
        bridge.server = nil;
    end
end

local function ensure_socket()
    if (socket ~= nil) then
        return true;
    end

    local ok, mod = pcall(require, 'socket');
    if (not ok or mod == nil) then
        log_error('LuaSocket is not available; bridge cannot listen.');
        return false;
    end

    socket = mod;
    return true;
end

local function start_server()
    if (bridge.server ~= nil) then
        return true;
    end

    if (not ensure_socket()) then
        return false;
    end

    local server, err = socket.bind(bridge.host, bridge.port);
    if (server == nil) then
        log_error(('Failed to bind %s:%d: %s'):fmt(bridge.host, bridge.port, tostring(err)));
        return false;
    end

    server:settimeout(0);
    bridge.server = server;
    log_info(('Listening on http://%s:%d.'):fmt(bridge.host, bridge.port));
    return true;
end

local function get_item_name(resources, item_id)
    local item = safe_read(function () return resources:GetItemById(item_id); end, nil);
    if (item == nil or item.Name == nil) then
        return '';
    end

    return clean_string(item.Name[bridge.language] or item.Name[1] or '');
end

local function get_zone_name(resources, zone_id)
    if (zone_id == nil) then
        return '';
    end

    return clean_string(safe_read(function () return resources:GetString('zones.names', zone_id); end, ''));
end

local function get_key_item_name(resources, key_item_id, fallback)
    if (key_item_id == nil or key_item_id < 0) then
        return fallback or '';
    end

    local name = clean_string(safe_read(function () return resources:GetString('keyitems.names', key_item_id); end, ''));
    if (#name == 0) then
        return fallback or '';
    end

    return name;
end

local function read_player_method(player, method_name, ...)
    local method = player ~= nil and safe_read(function () return player[method_name]; end, nil) or nil;
    if (method == nil) then
        return nil;
    end

    local args = { ... };
    return safe_read(function () return method(player, unpack(args)); end, nil);
end

local function currency_balance_json(key, name, value, source, observed_at)
    local fields = { };
    append_json_field(fields, 'key', key);
    append_json_field(fields, 'name', name);
    append_json_field(fields, 'value', value);
    append_json_field(fields, 'source', source);
    append_json_field(fields, 'observedAt', observed_at);
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function append_currency_balance(balances, key, name, value, source, observed_at)
    if (value == nil) then
        return;
    end

    table.insert(balances, currency_balance_json(key, name, value, source, observed_at));
end

local function currency_item_matches(name)
    local lower = clean_string(name):lower();
    if (#lower == 0) then
        return false;
    end

    for _, fragment in ipairs(currency_item_name_fragments) do
        if (lower:find(fragment, 1, true) ~= nil) then
            return true;
        end
    end

    return false;
end

local function currency_item_json(item)
    local fields = { };
    append_json_field(fields, 'id', item.id);
    append_json_field(fields, 'name', item.name);
    append_json_field(fields, 'total', item.total);
    append_json_field(fields, 'stacks', item.stacks);
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function currency_items_json(inventory, resources)
    local totals = { };
    local order = { };

    if (inventory == nil) then
        return json_array({});
    end

    for _, container in ipairs(containers) do
        local max = safe_read(function () return inventory:GetContainerCountMax(container.id); end, 0);
        for slot = 0, max do
            local item_entry = safe_read(function () return inventory:GetContainerItem(container.id, slot); end, nil);
            local item_id = item_entry ~= nil and safe_read(function () return item_entry.Id; end, 0) or 0;
            local count = item_entry ~= nil and safe_read(function () return item_entry.Count; end, 0) or 0;
            if (item_id ~= 0 and count > 0) then
                local name = get_item_name(resources, item_id);
                if (currency_item_matches(name)) then
                    local key = tostring(item_id);
                    if (totals[key] == nil) then
                        totals[key] = { id = item_id, name = name, total = 0, stacks = 0 };
                        table.insert(order, key);
                    end

                    totals[key].total = totals[key].total + count;
                    totals[key].stacks = totals[key].stacks + 1;
                end
            end
        end
    end

    local items = { };
    for _, key in ipairs(order) do
        table.insert(items, currency_item_json(totals[key]));
    end

    return json_array(items);
end

local function passive_currency_entry_json(entry)
    local fields = { };
    append_json_field(fields, 'section', entry.section);
    append_json_field(fields, 'name', entry.name);
    append_json_field(fields, 'total', entry.total);
    append_json_field(fields, 'breakdown', entry.breakdown);
    append_json_field(fields, 'iconId', entry.icon_id);
    append_json_field(fields, 'observedAt', entry.observed_at);
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function passive_currencies_json()
    local entries = { };
    for _, entry in pairs(bridge.passive_currency.entries) do
        table.insert(entries, passive_currency_entry_json(entry));
    end

    return json_array(entries);
end

local function currency_warnings_json(has_passive_entries)
    local warnings = {
        'AshitaMCP does not send the CatsEyeXI Trove currency request packet; full server-provided currency entries are only shown after the client has passively observed them.',
        'Physical currency-like items are inferred from inventory names and may not include every possible currency item.',
    };

    if (not has_passive_entries) then
        table.insert(warnings, 'No full CatsEyeXI currency ledger entries have been passively observed since the addon was loaded.');
    end

    return json_string_array(warnings);
end

local function currency_state_json()
    track_endpoint('currencyState');
    bridge.state_requests = bridge.state_requests + 1;
    bridge.last_state_request = os.date('%Y-%m-%d %H:%M:%S');

    local memory = AshitaCore:GetMemoryManager();
    local player = safe_read(function () return memory:GetPlayer(); end, nil);
    local inventory = safe_read(function () return memory:GetInventory(); end, nil);
    local resources = AshitaCore:GetResourceManager();
    local gil_item = inventory ~= nil and safe_read(function () return inventory:GetContainerItem(0, 0); end, nil) or nil;
    local gil = gil_item ~= nil and safe_read(function () return gil_item.Count; end, nil) or nil;
    local balances = { };

    append_currency_balance(balances, 'gil', 'Gil', gil, 'inventory:GetContainerItem(0, 0)', nil);
    append_currency_balance(balances, 'unity_accolades', 'Unity Accolades', read_player_method(player, 'GetUnityPoints'), 'player:GetUnityPoints()', nil);
    append_currency_balance(balances, 'sparks_of_eminence', 'Sparks of Eminence', bridge.passive_currency.sparks, 'passive packet 0x110/0x113', bridge.passive_currency.sparks_observed_at);
    append_currency_balance(balances, 'unity_accolades_observed', 'Unity Accolades (observed)', bridge.passive_currency.unity_accolades, 'passive packet 0x113', bridge.passive_currency.unity_accolades_observed_at);

    local passive_entries_count = 0;
    for _, _ in pairs(bridge.passive_currency.entries) do
        passive_entries_count = passive_entries_count + 1;
    end

    local fields = { };
    append_json_field(fields, 'ok', true);
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_raw_field(fields, 'balances', json_array(balances));
    append_json_raw_field(fields, 'currencyItems', currency_items_json(inventory, resources));
    append_json_field(fields, 'passiveCurrencyEntriesObserved', passive_entries_count);
    append_json_field(fields, 'passiveCurrencyLastObservedAt', bridge.passive_currency.last_observed_at);
    append_json_raw_field(fields, 'passiveCurrencies', passive_currencies_json());
    append_json_raw_field(fields, 'warnings', currency_warnings_json(passive_entries_count > 0));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function roe_completion_for_id(id)
    if (id == nil or id < 0 or id > 4095) then
        return nil;
    end

    local page = math.floor(id / 1024);
    local flags = bridge.passive_roe.completion_pages[page];
    if (flags == nil) then
        return nil;
    end

    local page_id = id % 1024;
    local byte = flags[math.floor(page_id / 8) + 1] or 0;
    return bit.band(byte, bit.lshift(1, page_id % 8)) ~= 0;
end

local function roe_objective_json(id, progress, slot, limited_time)
    local learned = bridge.passive_roe.objectives[id];
    local completed = roe_completion_for_id(id);
    local fields = { };

    append_json_field(fields, 'id', id);
    append_json_field(fields, 'name', learned ~= nil and learned.name or nil);
    append_json_field(fields, 'nameSource', learned ~= nil and learned.name ~= nil and 'passively observed client message' or nil);
    append_json_field(fields, 'selected', progress ~= nil);
    append_json_field(fields, 'slot', slot);
    append_json_field(fields, 'limitedTime', limited_time == true);
    append_json_field(fields, 'progress', progress);
    append_json_field(fields, 'target', learned ~= nil and learned.target or nil);
    append_json_field(fields, 'completed', completed);
    append_json_field(fields, 'completionKnown', completed ~= nil);
    append_json_field(fields, 'lastEventType', learned ~= nil and learned.last_event_type or nil);
    append_json_field(fields, 'lastEventMessageId', learned ~= nil and learned.last_message_id or nil);
    append_json_field(fields, 'lastObservedAt', learned ~= nil and learned.observed_at or nil);
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function roe_selected_json()
    local values = { };
    for slot, entry in ipairs(bridge.passive_roe.selected) do
        table.insert(values, roe_objective_json(entry.id, entry.progress, slot, false));
    end
    return json_array(values);
end

local function roe_limited_time_json()
    local entry = bridge.passive_roe.limited_time;
    if (entry == nil) then
        return 'null';
    end
    return roe_objective_json(entry.id, entry.progress, 31, true);
end

local function roe_completion_pages_json()
    local values = { };
    for page = 0, 3 do
        local fields = { };
        append_json_field(fields, 'page', page);
        append_json_field(fields, 'idStart', page * 1024);
        append_json_field(fields, 'idEnd', (page * 1024) + 1023);
        append_json_field(fields, 'observed', bridge.passive_roe.completion_pages[page] ~= nil);
        append_json_field(fields, 'observedAt', bridge.passive_roe.completion_page_observed_at[page]);
        table.insert(values, ('{%s}'):fmt(table.concat(fields, ',')));
    end
    return json_array(values);
end

local function roe_completion_flag_count()
    local count = 0;
    for page = 0, 3 do
        local flags = bridge.passive_roe.completion_pages[page];
        if (flags ~= nil) then
            for _, byte in ipairs(flags) do
                local value = byte;
                while value ~= 0 do
                    count = count + 1;
                    value = bit.band(value, value - 1);
                end
            end
        end
    end
    return count;
end

local function roe_completion_pages_observed()
    local count = 0;
    for page = 0, 3 do
        if (bridge.passive_roe.completion_pages[page] ~= nil) then
            count = count + 1;
        end
    end
    return count;
end

local function roe_event_json(event)
    local fields = { };
    append_json_field(fields, 'objectiveId', event.objective_id);
    append_json_field(fields, 'name', event.name);
    append_json_field(fields, 'eventType', event.event_type);
    append_json_field(fields, 'messageId', event.message_id);
    append_json_field(fields, 'progress', event.progress);
    append_json_field(fields, 'target', event.target);
    append_json_field(fields, 'observedAt', event.observed_at);
    append_json_field(fields, 'text', event.text);
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function roe_events_json(limit)
    local values = { };
    local first = math.max(1, #bridge.passive_roe.events - limit + 1);
    for index = #bridge.passive_roe.events, first, -1 do
        table.insert(values, roe_event_json(bridge.passive_roe.events[index]));
    end
    return json_array(values);
end

local function roe_warnings_json()
    local warnings = {
        'RoE state is passive: AshitaMCP never starts, cancels, claims, or requests objectives.',
        'The client does not expose a reliable all-available-objectives list here; unselected objectives are not reported as available.',
        'Objective names and targets appear only after matching client messages have been passively observed; objective ids remain authoritative when names are unresolved.',
    };
    if (bridge.passive_roe.selected_observed_at == nil) then
        table.insert(warnings, 'Selected-objective data has not been observed since this addon was loaded; zoning normally refreshes packet 0x111.');
    end
    if (roe_completion_pages_observed() < 4) then
        table.insert(warnings, 'Completion data is partial until all four packet 0x112 pages have been observed, normally after zoning.');
    end
    return json_string_array(warnings);
end

local function roe_state_json(params)
    track_endpoint('recordsOfEminenceState');
    local event_limit = bounded_number(params.eventlimit, 20, 0, 50);
    local fields = { };
    append_json_field(fields, 'ok', true);
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'source', 'passive incoming packets 0x111/0x112 plus client RoE messages');
    append_json_field(fields, 'selectedDataAvailable', bridge.passive_roe.selected_observed_at ~= nil);
    append_json_field(fields, 'selectedObservedAt', bridge.passive_roe.selected_observed_at);
    append_json_field(fields, 'selectedCount', #bridge.passive_roe.selected);
    append_json_field(fields, 'selectedCapacity', 30);
    append_json_raw_field(fields, 'selected', roe_selected_json());
    append_json_raw_field(fields, 'limitedTime', roe_limited_time_json());
    append_json_field(fields, 'completionDataComplete', roe_completion_pages_observed() == 4);
    append_json_field(fields, 'completionPagesObserved', roe_completion_pages_observed());
    append_json_field(fields, 'completionFlagCount', roe_completion_flag_count());
    append_json_field(fields, 'completionLastObservedAt', bridge.passive_roe.completion_last_observed_at);
    append_json_raw_field(fields, 'completionPages', roe_completion_pages_json());
    append_json_field(fields, 'sparks', bridge.passive_currency.sparks);
    append_json_field(fields, 'sparksObservedAt', bridge.passive_currency.sparks_observed_at);
    append_json_field(fields, 'unityAccolades', bridge.passive_currency.unity_accolades);
    append_json_field(fields, 'unityAccoladesObservedAt', bridge.passive_currency.unity_accolades_observed_at);
    append_json_raw_field(fields, 'recentEvents', roe_events_json(event_limit));
    append_json_raw_field(fields, 'warnings', roe_warnings_json());
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function roe_objectives_json(params)
    track_endpoint('recordsOfEminenceObjectives');
    local requested = split_names(params.ids or params.id);
    local selected_only = query_bool(params.selectedonly, false);
    local completed_only = query_bool(params.completedonly, false);
    local limit = bounded_number(params.limit, 200, 1, 500);
    local ids = { };
    local seen = { };
    local selected_by_id = { };

    for slot, entry in ipairs(bridge.passive_roe.selected) do
        selected_by_id[entry.id] = { progress = entry.progress, slot = slot };
    end
    if (bridge.passive_roe.limited_time ~= nil) then
        selected_by_id[bridge.passive_roe.limited_time.id] = { progress = bridge.passive_roe.limited_time.progress, slot = 31, limited_time = true };
    end

    local function add_id(value)
        local id = tonumber(value);
        if (id ~= nil) then
            id = math.floor(id);
            if (id >= 0 and id <= 4095 and not seen[id]) then
                seen[id] = true;
                table.insert(ids, id);
            end
        end
    end

    if (#requested > 0) then
        for _, value in ipairs(requested) do add_id(value); end
    elseif (completed_only) then
        for id = 0, 4095 do
            if (roe_completion_for_id(id) == true) then add_id(id); end
        end
    else
        for id, _ in pairs(selected_by_id) do add_id(id); end
        if (not selected_only) then
            for id, _ in pairs(bridge.passive_roe.objectives) do add_id(id); end
        end
    end

    table.sort(ids);
    local values = { };
    local truncated = false;
    for _, id in ipairs(ids) do
        local selected = selected_by_id[id];
        local completed = roe_completion_for_id(id);
        if ((not selected_only or selected ~= nil) and (not completed_only or completed == true)) then
            if (#values >= limit) then
                truncated = true;
                break;
            end
            table.insert(values, roe_objective_json(
                id,
                selected ~= nil and selected.progress or nil,
                selected ~= nil and selected.slot or nil,
                selected ~= nil and selected.limited_time == true));
        end
    end

    local fields = { };
    append_json_field(fields, 'ok', true);
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'count', #values);
    append_json_field(fields, 'truncated', truncated);
    append_json_field(fields, 'completionDataComplete', roe_completion_pages_observed() == 4);
    append_json_raw_field(fields, 'objectives', json_array(values));
    append_json_raw_field(fields, 'warnings', roe_warnings_json());
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function resolve_key_item_id(resources, value)
    local numeric = tonumber(value);
    if (numeric ~= nil) then
        return numeric;
    end

    local id = safe_read(function () return resources:GetString('keyitems.names', value, 2); end, nil);
    if (type(id) == 'number') then
        return id;
    end

    return nil;
end

local function cached_key_item_ownership(id)
    if (id == nil or id < 0) then
        return nil;
    end

    local table_index = math.floor(id / 512);
    local flags = bridge.passive_key_items.tables[table_index];
    if (flags == nil) then
        return nil;
    end

    local table_item_id = id % 512;
    local byte_index = math.floor(table_item_id / 8) + 1;
    local bit_mask = bit.lshift(1, table_item_id % 8);
    return bit.band(flags[byte_index] or 0, bit_mask) ~= 0;
end

local function key_item_ownership(player, id)
    local cached = cached_key_item_ownership(id);
    if (cached ~= nil) then
        return cached, 'packet_0x055';
    end

    -- AshitaCore's helper can return false when its key-item cache is not
    -- populated. A positive result is still useful, but an uncorroborated
    -- false must remain unknown instead of becoming a false negative.
    local ashita_has = safe_read(function () return player:HasKeyItem(id); end, nil);
    if (ashita_has == true) then
        return true, 'ashita_core';
    end

    return nil, 'unavailable';
end

local function position_json()
    local party = AshitaCore:GetMemoryManager():GetParty();
    local entity = AshitaCore:GetMemoryManager():GetEntity();
    local target_index = safe_read(function () return party:GetMemberTargetIndex(0); end, 0);
    local player_entity = safe_read(function () return GetPlayerEntity(); end, nil);

    local x = nil;
    local y = nil;
    local z = nil;
    local yaw = nil;

    if (player_entity ~= nil and player_entity.Movement ~= nil and player_entity.Movement.LocalPosition ~= nil) then
        x = safe_read(function () return player_entity.Movement.LocalPosition.X; end, nil);
        y = safe_read(function () return player_entity.Movement.LocalPosition.Y; end, nil);
        z = safe_read(function () return player_entity.Movement.LocalPosition.Z; end, nil);
        yaw = safe_read(function () return player_entity.Movement.LocalPosition.Yaw; end, nil);
    end

    if (x == nil and target_index ~= 0) then
        x = safe_read(function () return entity:GetLocalPositionX(target_index); end, nil);
        y = safe_read(function () return entity:GetLocalPositionY(target_index); end, nil);
        z = safe_read(function () return entity:GetLocalPositionZ(target_index); end, nil);
    end

    local fields = { };
    append_json_field(fields, 'targetIndex', target_index);
    append_json_field(fields, 'x', x);
    append_json_field(fields, 'y', y);
    append_json_field(fields, 'z', z);
    append_json_field(fields, 'yaw', yaw);

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function position_state_json()
    track_endpoint('positionState');

    local memory = AshitaCore:GetMemoryManager();
    local party = memory:GetParty();
    local entity = memory:GetEntity();
    local resources = AshitaCore:GetResourceManager();
    local zone_id = safe_read(function () return party:GetMemberZone(0); end, nil);
    local self_index = safe_read(function () return party:GetMemberTargetIndex(0); end, 0);
    local fields = { };

    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'zoneId', zone_id);
    append_json_field(fields, 'zoneName', get_zone_name(resources, zone_id));
    append_json_field(fields, 'selfTargetIndex', self_index);
    append_json_field(fields, 'heading', safe_read(function () return entity:GetHeading(self_index); end, nil));
    append_json_field(fields, 'movementSpeed', safe_read(function () return entity:GetMovementSpeed(self_index); end, nil));
    append_json_field(fields, 'status', safe_read(function () return entity:GetStatus(self_index); end, nil));
    append_json_raw_field(fields, 'position', position_json());
    append_json_raw_field(fields, 'selfEntity', entity_json(entity, self_index, true));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function player_json_body()
    bridge.state_requests = bridge.state_requests + 1;
    bridge.last_state_request = os.date('%Y-%m-%d %H:%M:%S');

    local memory = AshitaCore:GetMemoryManager();
    local party = memory:GetParty();
    local player = memory:GetPlayer();
    local resources = AshitaCore:GetResourceManager();

    local zone_id = safe_read(function () return party:GetMemberZone(0); end, nil);
    local nation = safe_read(function () return player:GetNation(); end, nil);
    local main_job = safe_read(function () return player:GetMainJob(); end, nil);
    local sub_job = safe_read(function () return player:GetSubJob(); end, nil);

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'loginStatus', safe_read(function () return player:GetLoginStatus(); end, nil));
    append_json_field(fields, 'nationId', nation);
    append_json_field(fields, 'nationName', nation_names[nation] or '');
    append_json_field(fields, 'rank', safe_read(function () return player:GetRank(); end, nil));
    append_json_field(fields, 'rankPoints', safe_read(function () return player:GetRankPoints(); end, nil));
    append_json_field(fields, 'mainJobId', main_job);
    append_json_field(fields, 'mainJob', job_names[main_job] or '');
    append_json_field(fields, 'mainJobLevel', safe_read(function () return player:GetMainJobLevel(); end, nil));
    append_json_field(fields, 'subJobId', sub_job);
    append_json_field(fields, 'subJob', job_names[sub_job] or '');
    append_json_field(fields, 'subJobLevel', safe_read(function () return player:GetSubJobLevel(); end, nil));
    append_json_field(fields, 'zoneId', zone_id);
    append_json_field(fields, 'zoneName', get_zone_name(resources, zone_id));
    append_json_raw_field(fields, 'position', position_json());

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function home_point_entry_json(entry)
    local fields = { };
    append_json_field(fields, 'index', entry.index);
    append_json_field(fields, 'byteIndex', math.floor(entry.index / 8));
    append_json_field(fields, 'bitIndex', entry.index % 8);
    append_json_field(fields, 'zoneId', entry.zone);
    append_json_field(fields, 'zoneName', entry.zone_name);
    append_json_field(fields, 'number', entry.number);
    append_json_field(fields, 'name', ('%s Home Point #%d'):fmt(entry.zone_name, entry.number));
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function read_travel_mask_byte(masks, byte_index)
    local direct = safe_read(function () return tonumber(masks[byte_index + 1]); end, nil);
    if (direct ~= nil) then
        return direct;
    end

    return safe_read(function ()
        local pointer = ffi.cast('const uint8_t*', masks);
        return tonumber(pointer[byte_index]);
    end, nil);
end

local function home_point_state_json()
    track_endpoint('homePointState');

    local memory = AshitaCore:GetMemoryManager();
    local player = safe_read(function () return memory:GetPlayer(); end, nil);
    local resources = AshitaCore:GetResourceManager();
    local respawn_zone_id = player ~= nil and safe_read(function () return player:GetHomepoint(); end, nil) or nil;
    local masks = player ~= nil and safe_read(function () return player:GetHomepointMasks(); end, nil) or nil;
    local raw_bytes = { };
    local home_point_bytes = { };
    local home_point_hex = { };
    local registered = { };
    local unmapped = { };
    local registration_data_available = masks ~= nil;

    if (masks ~= nil) then
        for byte_index = 0, 63, 1 do
            local value = read_travel_mask_byte(masks, byte_index);
            if (value == nil) then
                if (byte_index < 16) then
                    registration_data_available = false;
                end
                break;
            end

            table.insert(raw_bytes, value);
            if (byte_index < 16) then
                table.insert(home_point_bytes, value);
                table.insert(home_point_hex, ('%02X'):fmt(value));

                for bit_index = 0, 7, 1 do
                    if (bit.band(value, bit.lshift(1, bit_index)) ~= 0) then
                        local index = byte_index * 8 + bit_index;
                        local entry = home_points_by_index[index];
                        if (entry ~= nil) then
                            table.insert(registered, home_point_entry_json(entry));
                        else
                            table.insert(unmapped, index);
                        end
                    end
                end
            end
        end
    end

    local respawn_fields = { };
    append_json_field(respawn_fields, 'zoneId', respawn_zone_id);
    append_json_field(respawn_fields, 'zoneName', respawn_zone_id ~= nil and get_zone_name(resources, respawn_zone_id) or nil);
    append_json_field(respawn_fields, 'source', 'player:GetHomepoint()');

    local mask_fields = { };
    append_json_field(mask_fields, 'source', 'player:GetHomepointMasks()');
    append_json_field(mask_fields, 'sourceByteCount', 64);
    append_json_field(mask_fields, 'homePointByteCount', 16);
    append_json_field(mask_fields, 'homePointHex', #home_point_hex > 0 and table.concat(home_point_hex) or nil);
    append_json_raw_field(mask_fields, 'homePointBytes', json_array(home_point_bytes));
    append_json_raw_field(mask_fields, 'rawBytes', json_array(raw_bytes));

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_raw_field(fields, 'respawn', ('{%s}'):fmt(table.concat(respawn_fields, ',')));
    append_json_field(fields, 'registrationDataAvailable', registration_data_available);
    append_json_field(fields, 'registeredCount', #registered);
    append_json_raw_field(fields, 'registered', json_array(registered));
    append_json_raw_field(fields, 'unmappedRegisteredIndexes', json_array(unmapped));
    append_json_raw_field(fields, 'mask', ('{%s}'):fmt(table.concat(mask_fields, ',')));
    if (not registration_data_available) then
        append_json_field(fields, 'warning', 'AshitaCore home-point registration masks are not currently available.');
    end
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function survival_guide_entry_json(entry, resources)
    local zone_name = get_zone_name(resources, entry.zone);
    local fields = { };
    append_json_field(fields, 'index', entry.index);
    append_json_field(fields, 'unlockBit', entry.unlock_bit);
    append_json_field(fields, 'byteIndex', 16 + math.floor(entry.unlock_bit / 8));
    append_json_field(fields, 'survivalGuideByteIndex', math.floor(entry.unlock_bit / 8));
    append_json_field(fields, 'bitIndex', entry.unlock_bit % 8);
    append_json_field(fields, 'zoneId', entry.zone);
    append_json_field(fields, 'zoneName', zone_name);
    append_json_field(fields, 'name', ('%s Survival Guide'):fmt(zone_name));
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function survival_guide_state_json()
    track_endpoint('survivalGuideState');

    local player = safe_read(function () return AshitaCore:GetMemoryManager():GetPlayer(); end, nil);
    local resources = AshitaCore:GetResourceManager();
    local masks = player ~= nil and safe_read(function () return player:GetHomepointMasks(); end, nil) or nil;
    local mask_bytes = { };
    local mask_hex = { };
    local registered = { };
    local unmapped = { };
    local registration_data_available = masks ~= nil;

    if (masks ~= nil) then
        for byte_index = 0, 15, 1 do
            local value = read_travel_mask_byte(masks, 16 + byte_index);
            if (value == nil) then
                registration_data_available = false;
                break;
            end

            table.insert(mask_bytes, value);
            table.insert(mask_hex, ('%02X'):fmt(value));
        end
    end

    if (registration_data_available) then
        for _, entry in ipairs(survival_guides) do
            local byte_index = math.floor(entry.unlock_bit / 8);
            local value = mask_bytes[byte_index + 1];
            if (bit.band(value, bit.lshift(1, entry.unlock_bit % 8)) ~= 0) then
                table.insert(registered, survival_guide_entry_json(entry, resources));
            end
        end

        for unlock_bit = 0, 127, 1 do
            local byte_index = math.floor(unlock_bit / 8);
            local value = mask_bytes[byte_index + 1];
            if (bit.band(value, bit.lshift(1, unlock_bit % 8)) ~= 0 and survival_guides_by_unlock_bit[unlock_bit] == nil) then
                table.insert(unmapped, unlock_bit);
            end
        end
    end

    local mask_fields = { };
    append_json_field(mask_fields, 'source', 'player:GetHomepointMasks()');
    append_json_field(mask_fields, 'sourceByteOffset', 16);
    append_json_field(mask_fields, 'byteCount', 16);
    append_json_field(mask_fields, 'hex', #mask_hex > 0 and table.concat(mask_hex) or nil);
    append_json_raw_field(mask_fields, 'bytes', json_array(mask_bytes));

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'registrationDataAvailable', registration_data_available);
    append_json_field(fields, 'registeredCount', #registered);
    append_json_raw_field(fields, 'registered', json_array(registered));
    append_json_raw_field(fields, 'unmappedRegisteredBits', json_array(unmapped));
    append_json_raw_field(fields, 'mask', ('{%s}'):fmt(table.concat(mask_fields, ',')));
    if (not registration_data_available) then
        append_json_field(fields, 'warning', 'AshitaCore Survival Guide registration masks are not currently available.');
    end
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function runic_portal_entry_json(entry)
    local fields = { };
    append_json_field(fields, 'index', entry.index);
    append_json_field(fields, 'mask', entry.mask);
    append_json_field(fields, 'name', entry.name);
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function runic_portal_state_json()
    track_endpoint('runicPortalState');

    local observed = bridge.passive_runic_portals.mask ~= nil;
    local registered = { };
    if (observed) then
        for _, entry in ipairs(runic_portals) do
            if (bit.band(bridge.passive_runic_portals.mask, entry.mask) ~= 0) then
                table.insert(registered, runic_portal_entry_json(entry));
            end
        end
    end

    local observation_fields = { };
    append_json_field(observation_fields, 'source', 'passive incoming packet 0x034');
    append_json_field(observation_fields, 'zoneId', 50);
    append_json_field(observation_fields, 'zoneName', 'Aht Urhgan Whitegate');
    append_json_field(observation_fields, 'menuId', bridge.passive_runic_portals.menu_id);
    append_json_field(observation_fields, 'npcId', bridge.passive_runic_portals.npc_id);
    append_json_field(observation_fields, 'npcIndex', bridge.passive_runic_portals.npc_index);
    append_json_field(observation_fields, 'npcName', bridge.passive_runic_portals.npc_name);
    append_json_field(observation_fields, 'observedAt', bridge.passive_runic_portals.observed_at);

    local nyzul_registered = nil;
    if (observed) then
        nyzul_registered = bit.band(bridge.passive_runic_portals.mask, 0x40) ~= 0;
    end

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'registrationDataAvailable', observed);
    append_json_field(fields, 'registrationMask', bridge.passive_runic_portals.mask);
    append_json_field(fields, 'nyzulIsleRegistered', nyzul_registered);
    append_json_field(fields, 'registeredCount', #registered);
    append_json_raw_field(fields, 'registered', json_array(registered));
    append_json_raw_field(fields, 'observation', ('{%s}'):fmt(table.concat(observation_fields, ',')));
    if (not observed) then
        append_json_field(fields, 'warning', 'Runic Portal registration data has not been observed since this addon was loaded. Manually open the Runic Portal menu in Aht Urhgan Whitegate\'s Chamber of Passage, then query this endpoint again.');
    end
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function wallet_json_body()
    track_endpoint('wallet');
    bridge.state_requests = bridge.state_requests + 1;
    bridge.last_state_request = os.date('%Y-%m-%d %H:%M:%S');

    local inventory = safe_read(function () return AshitaCore:GetMemoryManager():GetInventory(); end, nil);
    local gil_item = inventory ~= nil and safe_read(function () return inventory:GetContainerItem(0, 0); end, nil) or nil;
    local gil = gil_item ~= nil and safe_read(function () return gil_item.Count; end, nil) or nil;

    local fields = { };
    append_json_field(fields, 'ok', gil ~= nil);
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'gil', gil);

    if (gil == nil) then
        append_json_field(fields, 'warning', 'Gil was not available from inventory container 0 slot 0.');
    end

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function key_item_to_json(player, resources, value)
    local id = resolve_key_item_id(resources, value);
    local resolved = id ~= nil and id >= 0;
    local has = nil;
    local ownership_source = 'unresolved';
    if (resolved) then
        has, ownership_source = key_item_ownership(player, id);
    end
    local fields = { };

    append_json_field(fields, 'query', value);
    append_json_field(fields, 'id', resolved and id or nil);
    append_json_field(fields, 'name', resolved and get_key_item_name(resources, id, value) or value);
    append_json_field(fields, 'has', has);
    append_json_field(fields, 'resolved', resolved);
    append_json_field(fields, 'ownershipSource', ownership_source);
    if (resolved and has == nil) then
        append_json_field(fields, 'warning', 'Ownership is unavailable until key-item packet 0x055 is observed; AshitaCore false was not trusted.');
    end

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function key_items_json_body(names)
    bridge.key_item_requests = bridge.key_item_requests + 1;
    bridge.last_key_item_request = os.date('%Y-%m-%d %H:%M:%S');

    if (names == nil or #names == 0) then
        names = default_key_item_names;
    end

    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resources = AshitaCore:GetResourceManager();
    local items = { };

    for _, name in ipairs(names) do
        table.insert(items, key_item_to_json(player, resources, name));
    end

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_raw_field(fields, 'items', json_array(items));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function game_state_json()
    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_raw_field(fields, 'player', player_json_body());
    append_json_raw_field(fields, 'keyItems', key_items_json_body(default_key_item_names));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function mission_candidate_json(nation, rank)
    local candidates = { };

    if (nation == 2 and rank == 2) then
        local fields = { };
        append_json_field(fields, 'line', 'Windurst');
        append_json_field(fields, 'mission', 'Lost for Words');
        append_json_field(fields, 'slug', 'windurst-2-1-lost-for-words');
        append_json_field(fields, 'confidence', 0.35);
        append_json_field(fields, 'reason', 'Inferred from Windurst nation and rank 2 only; confirm the current mission in the in-game mission menu.');
        table.insert(candidates, ('{%s}'):fmt(table.concat(fields, ',')));
    end

    return json_array(candidates);
end

local function resolve_cop_mission(value)
    if (value == nil or value <= 0) then
        return nil;
    end

    local resolved = nil;
    for _, mission in ipairs(cop_missions) do
        if (mission.id > value) then
            break;
        end
        resolved = mission;
    end
    return resolved;
end

local function passive_mission_json()
    local observed = bridge.passive_mission.current ~= nil;
    local current = bridge.passive_mission.current or { };
    local cop = resolve_cop_mission(current.cop);
    local cop_fields = { };
    append_json_field(cop_fields, 'line', 'Chains of Promathia');
    append_json_field(cop_fields, 'rawCurrentValue', current.cop);
    append_json_field(cop_fields, 'resolvedMissionId', cop and cop.id or nil);
    append_json_field(cop_fields, 'resolvedMission', cop and cop.name or nil);
    append_json_field(cop_fields, 'resolved', cop ~= nil);

    local raw_fields = { };
    append_json_field(raw_fields, 'nation', current.nation);
    append_json_field(raw_fields, 'nationMission', current.nation_mission);
    append_json_field(raw_fields, 'riseOfTheZilart', current.roz);
    append_json_field(raw_fields, 'chainsOfPromathia', current.cop);
    append_json_field(raw_fields, 'seekersOfAdoulin', current.soa);
    append_json_field(raw_fields, 'rhapsodiesOfVanadiel', current.rov);

    local fields = { };
    append_json_field(fields, 'source', 'passive incoming packet 0x056 subtype 0xFFFF');
    append_json_field(fields, 'observed', observed);
    append_json_field(fields, 'observedAt', bridge.passive_mission.observed_at);
    append_json_field(fields, 'requiresZoneChange', not observed);
    append_json_field(fields, 'resolutionRule', 'greatest known mission DAT id less than or equal to the packet value');
    append_json_raw_field(fields, 'chainsOfPromathia', ('{%s}'):fmt(table.concat(cop_fields, ',')));
    append_json_raw_field(fields, 'rawCurrentValues', ('{%s}'):fmt(table.concat(raw_fields, ',')));
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function mission_state_json()
    track_endpoint('missionState');

    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local nation = safe_read(function () return player:GetNation(); end, nil);
    local rank = safe_read(function () return player:GetRank(); end, nil);
    local warnings = {
        'AshitaCore has no direct mission-log getter; current mission data is captured passively from the normal incoming 0x056 zone packet.',
        'The mission packet identifies the current mission but not the exact mission substep or whether a particular NPC interaction has already occurred.',
        'Mission candidates remain conservative hints and should not override an observed packet mission.',
        'This endpoint is read-only and never sends commands, injects packets, feeds input, moves items, or automates gameplay.',
    };
    if (bridge.passive_mission.current == nil) then
        table.insert(warnings, 'No mission packet has been observed since the addon loaded; change zones once, then read mission_state again.');
    end
    local fields = { };

    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'directMissionLogAvailable', false);
    append_json_field(fields, 'passiveMissionLogAvailable', bridge.passive_mission.current ~= nil);
    append_json_raw_field(fields, 'player', player_json_body());
    append_json_raw_field(fields, 'missionLog', passive_mission_json());
    append_json_raw_field(fields, 'missionRelevantKeyItems', key_items_json_body(default_key_item_names));
    append_json_raw_field(fields, 'candidateGuides', mission_candidate_json(nation, rank));
    append_json_raw_field(fields, 'warnings', json_string_array(warnings));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function target_state_json()
    track_endpoint('targetState');

    local memory = AshitaCore:GetMemoryManager();
    local target = memory:GetTarget();
    local entity = memory:GetEntity();

    local primary_index = safe_read(function () return target:GetTargetIndex(0); end, 0);
    local sub_index = safe_read(function () return target:GetTargetIndex(1); end, 0);
    local focus_index = safe_read(function () return target:GetFocusTargetIndex(); end, 0);
    local is_sub_target_active = truthy(safe_read(function () return target:GetIsSubTargetActive(); end, false));
    local active_index = is_sub_target_active and sub_index or primary_index;

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'activeTargetIndex', active_index);
    append_json_field(fields, 'primaryTargetIndex', primary_index);
    append_json_field(fields, 'subTargetIndex', sub_index);
    append_json_field(fields, 'isSubTargetActive', is_sub_target_active);
    append_json_field(fields, 'focusTargetIndex', focus_index);
    append_json_field(fields, 'lastTargetIndex', safe_read(function () return target:GetLastTargetIndex(); end, nil));
    append_json_field(fields, 'lastTargetName', clean_string(safe_read(function () return target:GetLastTargetName(); end, '')));
    append_json_field(fields, 'windowName', clean_string(safe_read(function () return target:GetWindowName(); end, '')));
    append_json_field(fields, 'windowHpPercent', safe_read(function () return target:GetWindowHPPercent(); end, nil));
    append_json_field(fields, 'windowServerId', safe_read(function () return target:GetWindowServerId(); end, nil));
    append_json_raw_field(fields, 'activeTarget', entity_json(entity, active_index, true));
    append_json_raw_field(fields, 'primaryTarget', entity_json(entity, primary_index, true));
    append_json_raw_field(fields, 'subTarget', entity_json(entity, sub_index, true));
    append_json_raw_field(fields, 'focusTarget', entity_json(entity, focus_index, true));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function party_member_json(party, resources, index, self_zone)
    local active = truthy(safe_read(function () return party:GetMemberIsActive(index); end, false));
    local name = clean_string(safe_read(function () return party:GetMemberName(index); end, ''));
    local server_id = safe_read(function () return party:GetMemberServerId(index); end, 0);
    local target_index = safe_read(function () return party:GetMemberTargetIndex(index); end, 0);

    if (not active and server_id == 0 and #name == 0 and target_index == 0) then
        return nil;
    end

    local zone_id = safe_read(function () return party:GetMemberZone(index); end, nil);
    local main_job = safe_read(function () return party:GetMemberMainJob(index); end, nil);
    local sub_job = safe_read(function () return party:GetMemberSubJob(index); end, nil);
    local fields = { };

    append_json_field(fields, 'index', index);
    append_json_field(fields, 'active', active);
    append_json_field(fields, 'name', name);
    append_json_field(fields, 'serverId', server_id);
    append_json_field(fields, 'targetIndex', target_index);
    append_json_field(fields, 'hp', safe_read(function () return party:GetMemberHP(index); end, nil));
    append_json_field(fields, 'mp', safe_read(function () return party:GetMemberMP(index); end, nil));
    append_json_field(fields, 'tp', safe_read(function () return party:GetMemberTP(index); end, nil));
    append_json_field(fields, 'hpPercent', safe_read(function () return party:GetMemberHPPercent(index); end, nil));
    append_json_field(fields, 'mpPercent', safe_read(function () return party:GetMemberMPPercent(index); end, nil));
    append_json_field(fields, 'zoneId', zone_id);
    append_json_field(fields, 'zoneName', get_zone_name(resources, zone_id));
    append_json_field(fields, 'sameZone', zone_id ~= nil and self_zone ~= nil and zone_id == self_zone);
    append_json_field(fields, 'mainJobId', main_job);
    append_json_field(fields, 'mainJob', job_names[main_job] or '');
    append_json_field(fields, 'mainJobLevel', safe_read(function () return party:GetMemberMainJobLevel(index); end, nil));
    append_json_field(fields, 'subJobId', sub_job);
    append_json_field(fields, 'subJob', job_names[sub_job] or '');
    append_json_field(fields, 'subJobLevel', safe_read(function () return party:GetMemberSubJobLevel(index); end, nil));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function party_state_json()
    track_endpoint('partyState');

    local memory = AshitaCore:GetMemoryManager();
    local party = memory:GetParty();
    local resources = AshitaCore:GetResourceManager();
    local self_zone = safe_read(function () return party:GetMemberZone(0); end, nil);
    local members = { };

    for index = 0, 17, 1 do
        local member = party_member_json(party, resources, index, self_zone);
        if (member ~= nil) then
            table.insert(members, member);
        end
    end

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'zoneId', self_zone);
    append_json_field(fields, 'zoneName', get_zone_name(resources, self_zone));
    append_json_field(fields, 'memberCount', #members);
    append_json_raw_field(fields, 'members', json_array(members));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function buff_json(resources, slot, id, timer)
    local fields = { };
    append_json_field(fields, 'slot', slot);
    append_json_field(fields, 'id', id);
    append_json_field(fields, 'name', resource_string(resources, 'buffs.names', id));
    append_json_field(fields, 'timerRaw', timer);
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function ability_recast_json(resources, slot, timer_id, timer)
    local ability = safe_read(function () return resources:GetAbilityByTimerId(timer_id); end, nil);
    local fields = { };
    append_json_field(fields, 'slot', slot);
    append_json_field(fields, 'timerId', timer_id);
    append_json_field(fields, 'abilityId', ability ~= nil and safe_read(function () return ability.Id; end, nil) or nil);
    append_json_field(fields, 'name', resource_name(ability));
    append_json_field(fields, 'timerRaw', timer);
    append_json_field(fields, 'seconds', seconds_from_recast_timer(timer));
    append_json_field(fields, 'display', recast_display(timer));
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function spell_recast_json(resources, spell_id, timer)
    local spell = safe_read(function () return resources:GetSpellById(spell_id); end, nil);
    local fields = { };
    append_json_field(fields, 'spellId', spell_id);
    append_json_field(fields, 'name', resource_name(spell));
    append_json_field(fields, 'timerRaw', timer);
    append_json_field(fields, 'seconds', seconds_from_recast_timer(timer));
    append_json_field(fields, 'display', recast_display(timer));
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function buffs_and_recasts_json(params)
    track_endpoint('buffsAndRecasts');

    local include_zero = query_bool(params.includezero, false);
    local memory = AshitaCore:GetMemoryManager();
    local player = memory:GetPlayer();
    local recast = memory:GetRecast();
    local resources = AshitaCore:GetResourceManager();
    local buffs = { };
    local abilities = { };
    local spells = { };
    local icons = safe_read(function () return player:GetStatusIcons(); end, nil);
    local timers = safe_read(function () return player:GetStatusTimers(); end, nil);

    if (icons ~= nil) then
        for slot = 0, 31, 1 do
            local icon = safe_read(function () return icons[slot + 1]; end, nil);
            if (icon ~= nil and icon > 0 and icon ~= 255) then
                local timer = timers ~= nil and safe_read(function () return timers[slot + 1]; end, nil) or nil;
                table.insert(buffs, buff_json(resources, slot, icon, timer));
            end
        end
    end

    for slot = 0, 31, 1 do
        local timer_id = safe_read(function () return recast:GetAbilityTimerId(slot); end, 0);
        local timer = safe_read(function () return recast:GetAbilityTimer(slot); end, 0);
        if ((include_zero or timer > 0) and (timer_id ~= 0 or slot == 0)) then
            table.insert(abilities, ability_recast_json(resources, slot, timer_id, timer));
        end
    end

    for spell_id = 0, 1024, 1 do
        local timer = safe_read(function () return recast:GetSpellTimer(spell_id); end, 0);
        if (include_zero or timer > 0) then
            table.insert(spells, spell_recast_json(resources, spell_id, timer));
        end
    end

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'includeZero', include_zero);
    append_json_raw_field(fields, 'buffs', json_array(buffs));
    append_json_raw_field(fields, 'abilityRecasts', json_array(abilities));
    append_json_raw_field(fields, 'spellRecasts', json_array(spells));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function known_spell_json(player, resources, query)
    local numeric = tonumber(query);
    local spell = nil;
    local id = nil;

    if (numeric ~= nil) then
        id = math.floor(numeric);
        spell = safe_read(function () return resources:GetSpellById(id); end, nil);
    else
        spell = safe_read(function () return resources:GetSpellByName(query, 0); end, nil);
        if (spell ~= nil) then
            id = safe_read(function () return spell.Index; end, safe_read(function () return spell.Id; end, nil));
        end
    end

    local resolved = id ~= nil;
    local fields = { };
    append_json_field(fields, 'query', query);
    append_json_field(fields, 'id', id);
    append_json_field(fields, 'name', resource_name(spell));
    append_json_field(fields, 'known', resolved and safe_read(function () return player:HasSpell(id); end, false) or false);
    append_json_field(fields, 'resolved', resolved);
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function known_ability_json(player, resources, query, check_kind)
    local numeric = tonumber(query);
    local ability = nil;
    local id = nil;

    if (numeric ~= nil) then
        id = math.floor(numeric);
        ability = safe_read(function () return resources:GetAbilityById(id); end, nil);
    else
        ability = safe_read(function () return resources:GetAbilityByName(query, 0); end, nil);
        if (ability ~= nil) then
            id = safe_read(function () return ability.Id; end, nil);
        end
    end

    local resolved = id ~= nil;
    local known = false;
    if (resolved and check_kind == 'weaponSkill') then
        known = safe_read(function () return player:HasWeaponSkill(id); end, false);
    elseif (resolved and check_kind == 'petCommand') then
        known = safe_read(function () return player:HasPetCommand(id); end, false);
    elseif (resolved) then
        known = safe_read(function () return player:HasAbility(id); end, false);
    end

    local fields = { };
    append_json_field(fields, 'query', query);
    append_json_field(fields, 'id', id);
    append_json_field(fields, 'name', resource_name(ability));
    append_json_field(fields, 'recastTimerId', ability ~= nil and safe_read(function () return ability.RecastTimerId; end, nil) or nil);
    append_json_field(fields, 'known', known);
    append_json_field(fields, 'resolved', resolved);
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function known_trait_json(player, resources, query)
    local id = tonumber(query);
    if (id ~= nil) then
        id = math.floor(id);
    end

    local resolved = id ~= nil;
    local fields = { };
    append_json_field(fields, 'query', query);
    append_json_field(fields, 'id', id);
    append_json_field(fields, 'name', resolved and resource_string(resources, 'traits.names', id) or '');
    append_json_field(fields, 'known', resolved and safe_read(function () return player:HasTrait(id); end, false) or false);
    append_json_field(fields, 'resolved', resolved);
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function known_spells_abilities_json(params)
    track_endpoint('knownSpellsAbilities');

    local spell_queries = split_names(params.spells);
    local ability_queries = split_names(params.abilities);
    local weapon_skill_queries = split_names(params.weaponskills);
    local trait_queries = split_names(params.traits);
    local pet_command_queries = split_names(params.petcommands);

    if (#spell_queries == 0 and #ability_queries == 0 and #weapon_skill_queries == 0 and #trait_queries == 0 and #pet_command_queries == 0) then
        spell_queries = default_known_spells;
        ability_queries = default_known_abilities;
    end

    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resources = AshitaCore:GetResourceManager();
    local spells = { };
    local abilities = { };
    local weapon_skills = { };
    local traits = { };
    local pet_commands = { };

    for _, query in ipairs(spell_queries) do
        table.insert(spells, known_spell_json(player, resources, query));
    end

    for _, query in ipairs(ability_queries) do
        table.insert(abilities, known_ability_json(player, resources, query, 'ability'));
    end

    for _, query in ipairs(weapon_skill_queries) do
        table.insert(weapon_skills, known_ability_json(player, resources, query, 'weaponSkill'));
    end

    for _, query in ipairs(trait_queries) do
        table.insert(traits, known_trait_json(player, resources, query));
    end

    for _, query in ipairs(pet_command_queries) do
        table.insert(pet_commands, known_ability_json(player, resources, query, 'petCommand'));
    end

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'hasSpellData', safe_read(function () return player:HasSpellData(); end, false));
    append_json_field(fields, 'hasAbilityData', safe_read(function () return player:HasAbilityData(); end, false));
    append_json_raw_field(fields, 'spells', json_array(spells));
    append_json_raw_field(fields, 'abilities', json_array(abilities));
    append_json_raw_field(fields, 'weaponSkills', json_array(weapon_skills));
    append_json_raw_field(fields, 'traits', json_array(traits));
    append_json_raw_field(fields, 'petCommands', json_array(pet_commands));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function equipment_slot_json(inventory, resources, slot)
    local equipped = safe_read(function () return inventory:GetEquippedItem(slot.id); end, nil);
    local container_id = nil;
    local container_slot = nil;
    local item = nil;

    if (equipped ~= nil and equipped.Index ~= nil and equipped.Index ~= 0) then
        container_id = bit.band(equipped.Index, 0xFF00) / 0x0100;
        container_slot = equipped.Index % 0x0100;
        item = safe_read(function () return inventory:GetContainerItem(container_id, container_slot); end, nil);
    end

    local has_item = item ~= nil and item.Id ~= nil and item.Id ~= 0 and item.Id ~= 65535;
    local fields = { };
    append_json_field(fields, 'slotId', slot.id);
    append_json_field(fields, 'slotName', slot.name);
    append_json_field(fields, 'equippedIndex', equipped ~= nil and equipped.Index or nil);
    append_json_field(fields, 'containerId', container_id);
    append_json_field(fields, 'containerSlot', container_slot);
    append_json_field(fields, 'itemId', has_item and item.Id or nil);
    append_json_field(fields, 'name', has_item and get_item_name(resources, item.Id) or '');
    append_json_field(fields, 'count', has_item and item.Count or nil);
    append_json_field(fields, 'flags', has_item and item.Flags or nil);
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function equipment_state_json()
    track_endpoint('equipmentState');

    local inventory = AshitaCore:GetMemoryManager():GetInventory();
    local resources = AshitaCore:GetResourceManager();
    local slots = { };

    for _, slot in ipairs(equipment_slots) do
        table.insert(slots, equipment_slot_json(inventory, resources, slot));
    end

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_raw_field(fields, 'slots', json_array(slots));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function visible_entities_json(params)
    track_endpoint('visibleEntities');

    local max_distance = bounded_number(params.maxdistance, 50, 1, 100);
    local limit = bounded_number(params.limit, 50, 1, 100);
    local include_self = query_bool(params.includeself, false);
    local memory = AshitaCore:GetMemoryManager();
    local party = memory:GetParty();
    local entity = memory:GetEntity();
    local self_index = safe_read(function () return party:GetMemberTargetIndex(0); end, 0);
    local map_size = safe_read(function () return entity:GetEntityMapSize(); end, 0);
    local scan_max = math.min(map_size, 0x900);
    local entities = { };

    for index = 0, scan_max, 1 do
        if (#entities >= limit) then
            break;
        end

        if ((include_self or index ~= self_index) and has_visible_render_flag(entity, index)) then
            local name = clean_string(safe_read(function () return entity:GetName(index); end, ''));
            local server_id = safe_read(function () return entity:GetServerId(index); end, 0);
            local distance = entity_distance(entity, index);

            if (#name > 0 and server_id ~= 0 and distance ~= nil and distance <= max_distance) then
                table.insert(entities, entity_json(entity, index, true));
            end
        end
    end

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_field(fields, 'maxDistance', max_distance);
    append_json_field(fields, 'limit', limit);
    append_json_field(fields, 'includeSelf', include_self);
    append_json_field(fields, 'scanned', scan_max);
    append_json_field(fields, 'count', #entities);
    append_json_raw_field(fields, 'entities', json_array(entities));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function read_tail_lines(path, limit)
    local file = io.open(path, 'r');
    if (file == nil) then
        return nil;
    end

    local lines = { };
    for line in file:lines() do
        table.insert(lines, clean_string(line));
        if (#lines > limit) then
            table.remove(lines, 1);
        end
    end

    file:close();
    return lines;
end

local function chat_log_tail_json(params)
    track_endpoint('chatLogTail');

    local line_count = bounded_number(params.lines, 40, 1, 200);
    local character = get_character_name();
    local path = ('%schatlogs\\%s_%s.log'):fmt(AshitaCore:GetInstallPath(), character, os.date('%Y.%m.%d'));
    local lines = read_tail_lines(path, line_count);
    local line_json = { };

    if (lines ~= nil) then
        for _, line in ipairs(lines) do
            table.insert(line_json, json_value(line));
        end
    end

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', character);
    append_json_field(fields, 'path', path);
    append_json_field(fields, 'requestedLines', line_count);
    append_json_field(fields, 'available', lines ~= nil);
    append_json_field(fields, 'lineCount', lines ~= nil and #lines or 0);
    append_json_raw_field(fields, 'lines', json_array(line_json));

    if (lines == nil) then
        append_json_field(fields, 'warning', 'Current character chat log file was not found.');
    end

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function item_to_json(resources, item_entry, slot)
    local fields = { };

    append_json_field(fields, 'slot', slot);
    append_json_field(fields, 'id', item_entry.Id);
    append_json_field(fields, 'index', item_entry.Index);
    append_json_field(fields, 'name', get_item_name(resources, item_entry.Id));
    append_json_field(fields, 'count', item_entry.Count);
    append_json_field(fields, 'flags', item_entry.Flags);
    append_json_field(fields, 'price', item_entry.Price);

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function container_to_json(inventory, resources, container)
    local max = safe_read(function () return inventory:GetContainerCountMax(container.id); end, 0);
    local count = safe_read(function () return inventory:GetContainerCount(container.id); end, 0);
    local items = { };

    for slot = 0, max, 1 do
        local item_entry = safe_read(function () return inventory:GetContainerItem(container.id, slot); end, nil);
        if (item_entry ~= nil and item_entry.Id ~= 0 and item_entry.Id ~= 65535) then
            table.insert(items, item_to_json(resources, item_entry, slot));
        end
    end

    local fields = { };
    append_json_field(fields, 'id', container.id);
    append_json_field(fields, 'name', container.name);
    append_json_field(fields, 'max', max);
    append_json_field(fields, 'count', count);
    table.insert(fields, ('"items":[%s]'):fmt(table.concat(items, ',')));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function container_summary_to_json(container, max, count)
    local fields = { };
    append_json_field(fields, 'id', container.id);
    append_json_field(fields, 'name', container.name);
    append_json_field(fields, 'max', max);
    append_json_field(fields, 'count', count);
    append_json_field(fields, 'free', math.max(max - count, 0));
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function item_summary_container_json(container)
    local fields = { };
    append_json_field(fields, 'id', container.id);
    append_json_field(fields, 'name', container.name);
    append_json_field(fields, 'count', container.count);
    append_json_field(fields, 'stacks', container.stacks);
    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function item_summary_to_json(summary)
    local container_values = { };

    for _, container in pairs(summary.containers) do
        table.insert(container_values, container);
    end

    table.sort(container_values, function (left, right)
        return left.id < right.id;
    end);

    local container_json = { };
    for _, container in ipairs(container_values) do
        table.insert(container_json, item_summary_container_json(container));
    end

    local fields = { };
    append_json_field(fields, 'id', summary.id);
    append_json_field(fields, 'name', summary.name);
    append_json_field(fields, 'totalCount', summary.total_count);
    append_json_field(fields, 'stacks', summary.stacks);
    append_json_field(fields, 'flags', summary.flags);
    append_json_field(fields, 'price', summary.price);
    append_json_raw_field(fields, 'containers', json_array(container_json));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function inventory_summary_json(params)
    track_endpoint('inventorySummary');
    bridge.inventory_requests = bridge.inventory_requests + 1;
    bridge.last_inventory_request = os.date('%Y-%m-%d %H:%M:%S');

    local include_items = query_bool(params.includeitems, true);
    local item_limit = bounded_number(params.limit, 250, 1, 1000);
    local duplicate_limit = bounded_number(params.duplicatelimit, 100, 1, 1000);
    local inventory = AshitaCore:GetMemoryManager():GetInventory();
    local resources = AshitaCore:GetResourceManager();
    local container_json = { };
    local item_lookup = { };
    local item_order = { };
    local total_slots = 0;
    local used_slots = 0;
    local item_stacks = 0;
    local total_item_quantity = 0;

    for _, container in ipairs(containers) do
        local max = safe_read(function () return inventory:GetContainerCountMax(container.id); end, 0);
        local count = safe_read(function () return inventory:GetContainerCount(container.id); end, 0);
        total_slots = total_slots + max;
        used_slots = used_slots + count;
        table.insert(container_json, container_summary_to_json(container, max, count));

        for slot = 0, max, 1 do
            local item_entry = safe_read(function () return inventory:GetContainerItem(container.id, slot); end, nil);
            if (item_entry ~= nil and item_entry.Id ~= nil and item_entry.Id ~= 0 and item_entry.Id ~= 65535) then
                local id = item_entry.Id;
                local key = tostring(id);
                local quantity = item_entry.Count or 0;
                local summary = item_lookup[key];

                if (summary == nil) then
                    summary = {
                        id = id,
                        name = get_item_name(resources, id),
                        total_count = 0,
                        stacks = 0,
                        flags = item_entry.Flags,
                        price = item_entry.Price,
                        containers = { },
                    };
                    item_lookup[key] = summary;
                    table.insert(item_order, summary);
                end

                local container_summary = summary.containers[container.id];
                if (container_summary == nil) then
                    container_summary = {
                        id = container.id,
                        name = container.name,
                        count = 0,
                        stacks = 0,
                    };
                    summary.containers[container.id] = container_summary;
                end

                summary.total_count = summary.total_count + quantity;
                summary.stacks = summary.stacks + 1;
                container_summary.count = container_summary.count + quantity;
                container_summary.stacks = container_summary.stacks + 1;
                item_stacks = item_stacks + 1;
                total_item_quantity = total_item_quantity + quantity;
            end
        end
    end

    table.sort(item_order, function (left, right)
        if (left.name == right.name) then
            return left.id < right.id;
        end

        return left.name < right.name;
    end);

    local item_json = { };
    if (include_items) then
        for index, summary in ipairs(item_order) do
            if (index > item_limit) then
                break;
            end

            table.insert(item_json, item_summary_to_json(summary));
        end
    end

    local duplicate_json = { };
    for _, summary in ipairs(item_order) do
        if (#duplicate_json >= duplicate_limit) then
            break;
        end

        if (summary.stacks > 1) then
            table.insert(duplicate_json, item_summary_to_json(summary));
        end
    end

    local totals = { };
    append_json_field(totals, 'containerCount', #containers);
    append_json_field(totals, 'totalSlots', total_slots);
    append_json_field(totals, 'usedSlots', used_slots);
    append_json_field(totals, 'freeSlots', math.max(total_slots - used_slots, 0));
    append_json_field(totals, 'itemKinds', #item_order);
    append_json_field(totals, 'itemStacks', item_stacks);
    append_json_field(totals, 'totalItemQuantity', total_item_quantity);
    append_json_field(totals, 'itemTotalsReturned', #item_json);
    append_json_field(totals, 'itemTotalsAvailable', #item_order);
    append_json_field(totals, 'duplicateStacksReturned', #duplicate_json);

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    append_json_raw_field(fields, 'totals', ('{%s}'):fmt(table.concat(totals, ',')));
    append_json_raw_field(fields, 'containers', json_array(container_json));
    append_json_raw_field(fields, 'itemTotals', json_array(item_json));
    append_json_raw_field(fields, 'duplicateStacks', json_array(duplicate_json));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function inventory_json()
    bridge.inventory_requests = bridge.inventory_requests + 1;
    bridge.last_inventory_request = os.date('%Y-%m-%d %H:%M:%S');

    local inventory = AshitaCore:GetMemoryManager():GetInventory();
    local resources = AshitaCore:GetResourceManager();
    local container_json = { };

    for _, container in ipairs(containers) do
        table.insert(container_json, container_to_json(inventory, resources, container));
    end

    local fields = { };
    append_json_field(fields, 'schema', 1);
    append_json_field(fields, 'capturedAt', os.date('!%Y-%m-%dT%H:%M:%SZ'));
    append_json_field(fields, 'character', get_character_name());
    table.insert(fields, ('"containers":[%s]'):fmt(table.concat(container_json, ',')));

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function status_json()
    local status = bridge.server ~= nil and 'listening' or 'stopped';
    local fields = { };

    append_json_field(fields, 'ok', true);
    append_json_field(fields, 'status', status);
    append_json_field(fields, 'host', bridge.host);
    append_json_field(fields, 'port', bridge.port);
    append_json_field(fields, 'baseUrl', ('http://%s:%d'):fmt(bridge.host, bridge.port));
    append_json_field(fields, 'clients', #bridge.clients);
    append_json_field(fields, 'inventoryRequests', bridge.inventory_requests);
    append_json_field(fields, 'stateRequests', bridge.state_requests);
    append_json_field(fields, 'keyItemRequests', bridge.key_item_requests);
    append_json_field(fields, 'lastInventoryRequest', bridge.last_inventory_request);
    append_json_field(fields, 'lastStateRequest', bridge.last_state_request);
    append_json_field(fields, 'lastKeyItemRequest', bridge.last_key_item_request);
    append_json_raw_field(fields, 'endpointRequests', endpoint_requests_json());
    append_json_raw_field(fields, 'lastEndpointRequests', last_endpoint_requests_json());

    return ('{%s}'):fmt(table.concat(fields, ','));
end

local function send_http_response(client, status, content_type, body)
    local reason = status == 200 and 'OK' or status == 404 and 'Not Found' or status == 405 and 'Method Not Allowed' or 'Error';
    body = body or '';

    local response = table.concat({
        ('HTTP/1.1 %d %s'):fmt(status, reason),
        ('Content-Type: %s'):fmt(content_type or 'text/plain; charset=utf-8'),
        ('Content-Length: %d'):fmt(#body),
        'Connection: close',
        '',
        body,
    }, '\r\n');

    pcall(function () client.sock:send(response); end);
    client.closed = true;
end

local function handle_http_request(client, line)
    local method, path = line:match('^(%u+)%s+([^%s]+)%s+HTTP/%d%.%d');
    if (method == nil) then
        return false;
    end

    if (method ~= 'GET') then
        send_http_response(client, 405, 'application/json; charset=utf-8', '{"ok":false,"error":"method not allowed"}');
        return true;
    end

    local raw_path = path;
    local query = '';
    path, query = raw_path:match('^([^?]*)%??(.*)$');
    local params = parse_query(query);

    if (path == '/' or path == '/status') then
        send_http_response(client, 200, 'application/json; charset=utf-8', status_json());
        return true;
    end

    if (path == '/player') then
        send_http_response(client, 200, 'application/json; charset=utf-8', player_json_body());
        return true;
    end

    if (path == '/home-point-state') then
        send_http_response(client, 200, 'application/json; charset=utf-8', home_point_state_json());
        return true;
    end

    if (path == '/survival-guide-state') then
        send_http_response(client, 200, 'application/json; charset=utf-8', survival_guide_state_json());
        return true;
    end

    if (path == '/runic-portal-state') then
        send_http_response(client, 200, 'application/json; charset=utf-8', runic_portal_state_json());
        return true;
    end

    if (path == '/wallet') then
        send_http_response(client, 200, 'application/json; charset=utf-8', wallet_json_body());
        return true;
    end

    if (path == '/currency-state') then
        send_http_response(client, 200, 'application/json; charset=utf-8', currency_state_json());
        return true;
    end

    if (path == '/records-of-eminence-state' or path == '/roe-state') then
        send_http_response(client, 200, 'application/json; charset=utf-8', roe_state_json(params));
        return true;
    end

    if (path == '/records-of-eminence-objectives' or path == '/roe-objectives') then
        send_http_response(client, 200, 'application/json; charset=utf-8', roe_objectives_json(params));
        return true;
    end

    if (path == '/key-items') then
        send_http_response(client, 200, 'application/json; charset=utf-8', key_items_json_body(split_names(params.names)));
        return true;
    end

    if (path == '/game-state') then
        send_http_response(client, 200, 'application/json; charset=utf-8', game_state_json());
        return true;
    end

    if (path == '/position-state') then
        send_http_response(client, 200, 'application/json; charset=utf-8', position_state_json());
        return true;
    end

    if (path == '/mission-state') then
        send_http_response(client, 200, 'application/json; charset=utf-8', mission_state_json());
        return true;
    end

    if (path == '/target-state') then
        send_http_response(client, 200, 'application/json; charset=utf-8', target_state_json());
        return true;
    end

    if (path == '/party-state') then
        send_http_response(client, 200, 'application/json; charset=utf-8', party_state_json());
        return true;
    end

    if (path == '/buffs-and-recasts') then
        send_http_response(client, 200, 'application/json; charset=utf-8', buffs_and_recasts_json(params));
        return true;
    end

    if (path == '/known-spells-abilities') then
        send_http_response(client, 200, 'application/json; charset=utf-8', known_spells_abilities_json(params));
        return true;
    end

    if (path == '/resource-lookup') then
        send_http_response(client, 200, 'application/json; charset=utf-8', resource_lookup_json(params));
        return true;
    end

    if (path == '/equipment-state') then
        send_http_response(client, 200, 'application/json; charset=utf-8', equipment_state_json());
        return true;
    end

    if (path == '/visible-entities') then
        send_http_response(client, 200, 'application/json; charset=utf-8', visible_entities_json(params));
        return true;
    end

    if (path == '/chat-log-tail') then
        send_http_response(client, 200, 'application/json; charset=utf-8', chat_log_tail_json(params));
        return true;
    end

    if (path == '/inventory') then
        send_http_response(client, 200, 'application/json; charset=utf-8', inventory_json());
        return true;
    end

    if (path == '/inventory-summary') then
        send_http_response(client, 200, 'application/json; charset=utf-8', inventory_summary_json(params));
        return true;
    end

    send_http_response(client, 404, 'application/json; charset=utf-8', '{"ok":false,"error":"not found"}');
    return true;
end

local function process_line(client, line)
    local request = line:gsub('\r', ''):trim();
    if (#request == 0) then
        return;
    end

    if (handle_http_request(client, request)) then
        return;
    end

    send_http_response(client, 400, 'application/json; charset=utf-8', '{"ok":false,"error":"bad request"}');
end

local function accept_clients()
    if (bridge.server == nil) then
        return;
    end

    while true do
        local client = bridge.server:accept();
        if (client == nil) then
            return;
        end

        client:settimeout(0);
        bridge.clients:append(T{ sock = client, buffer = '' });
    end
end

local function poll_clients()
    for i = #bridge.clients, 1, -1 do
        local client = bridge.clients[i];
        local chunk, err, partial = client.sock:receive(4096);
        local data = chunk or partial;

        if (data ~= nil and #data > 0) then
            client.buffer = client.buffer .. data;

            while true do
                local newline = client.buffer:find('\n', 1, true);
                if (newline == nil) then
                    break;
                end

                local line = client.buffer:sub(1, newline - 1);
                client.buffer = client.buffer:sub(newline + 1);
                process_line(client, line);

                if (client.closed) then
                    break;
                end
            end
        end

        if (client.closed or err == 'closed') then
            close_client(i);
        end
    end
end

local function print_help()
    log_info('Available commands:');
    print(chat.header(addon.name):append(chat.message('/amcp status - Show endpoint status.')));
    print(chat.header(addon.name):append(chat.message('/amcp restart - Restart the local listener.')));
end

local function packet_read_u16(data, offset)
    local lo = safe_read(function () return struct.unpack('B', data, offset + 1); end, 0);
    local hi = safe_read(function () return struct.unpack('B', data, offset + 2); end, 0);
    return lo + bit.lshift(hi, 8);
end

local function packet_read_u32(data, offset)
    local b0 = safe_read(function () return struct.unpack('B', data, offset + 1); end, 0);
    local b1 = safe_read(function () return struct.unpack('B', data, offset + 2); end, 0);
    local b2 = safe_read(function () return struct.unpack('B', data, offset + 3); end, 0);
    local b3 = safe_read(function () return struct.unpack('B', data, offset + 4); end, 0);
    return b0 + bit.lshift(b1, 8) + bit.lshift(b2, 16) + bit.lshift(b3, 24);
end

local function packet_read_i32(data, offset)
    local value = packet_read_u32(data, offset);
    if (value >= 0x80000000) then
        return value - 0x100000000;
    end

    return value;
end

local function packet_read_string(data, offset, max_len)
    local bytes = { };
    for i = 1, max_len do
        local byte = safe_read(function () return struct.unpack('B', data, offset + i); end, 0);
        if (byte == 0) then
            break;
        end

        table.insert(bytes, string.char(byte));
    end

    return table.concat(bytes);
end

local function observe_mission_packet(data)
    -- The subtype is the trailing u16 at 0x24 for every 0x056 variant.
    if (data == nil or #data < 0x26 or packet_read_u16(data, 0x24) ~= 0xFFFF) then
        return;
    end

    bridge.passive_mission.current = T{
        nation = packet_read_i32(data, 0x04),
        nation_mission = packet_read_i32(data, 0x08),
        roz = packet_read_i32(data, 0x0C),
        cop = packet_read_i32(data, 0x10),
        soa = packet_read_i32(data, 0x1C),
        rov = packet_read_i32(data, 0x20),
    };
    bridge.passive_mission.observed_at = os.date('!%Y-%m-%dT%H:%M:%SZ');
end

local function observe_custom_currency_packet(data)
    local action = safe_read(function () return struct.unpack('B', data, 0x04 + 1); end, nil);
    if (action ~= 6) then
        return;
    end

    local section = clean_string(packet_read_string(data, 0x08, 15));
    local name = clean_string(packet_read_string(data, 0x18, 23));
    if (#section == 0 or #name == 0) then
        return;
    end

    local observed_at = os.date('!%Y-%m-%dT%H:%M:%SZ');
    local key = ('%s:%s'):fmt(section, name);
    bridge.passive_currency.entries[key] = {
        section = section,
        name = name,
        total = packet_read_i32(data, 0x30),
        breakdown = clean_string(packet_read_string(data, 0x34, 71)),
        icon_id = packet_read_u16(data, 0x06),
        observed_at = observed_at,
    };
    bridge.passive_currency.last_observed_at = observed_at;
end

local function observe_key_item_packet(data)
    if (data == nil or #data < 0x86) then
        return;
    end

    local table_index = packet_read_u16(data, 0x84);
    if (table_index < 0 or table_index > 127) then
        return;
    end

    local flags = { };
    for byte_index = 0, 63 do
        flags[byte_index + 1] = safe_read(
            function () return struct.unpack('B', data, 0x04 + byte_index + 1); end,
            0);
    end

    bridge.passive_key_items.tables[table_index] = flags;
    bridge.passive_key_items.last_observed_at = os.date('!%Y-%m-%dT%H:%M:%SZ');
end

local function observe_roe_active_packet(data)
    if (data == nil or #data < 0x104) then
        return;
    end

    local selected = T{ };
    for slot = 0, 29 do
        local packed = packet_read_u32(data, 0x04 + (slot * 4));
        local id = bit.band(packed, 0x0FFF);
        local progress = bit.rshift(packed, 12);
        if (id > 0) then
            selected:append(T{ id = id, progress = progress });
        end
    end

    local limited_packed = packet_read_u32(data, 0x100);
    local limited_id = bit.band(limited_packed, 0x0FFF);
    bridge.passive_roe.selected = selected;
    bridge.passive_roe.limited_time = limited_id > 0 and T{
        id = limited_id,
        progress = bit.rshift(limited_packed, 12),
    } or nil;
    bridge.passive_roe.selected_observed_at = os.date('!%Y-%m-%dT%H:%M:%SZ');
end

local function observe_roe_completion_packet(data)
    if (data == nil or #data < 0x88) then
        return;
    end

    local page = packet_read_u32(data, 0x84);
    if (page < 0 or page > 3) then
        return;
    end

    local flags = T{ };
    for byte_index = 0, 127 do
        flags:append(safe_read(function () return struct.unpack('B', data, 0x04 + byte_index + 1); end, 0));
    end

    local observed_at = os.date('!%Y-%m-%dT%H:%M:%SZ');
    bridge.passive_roe.completion_pages[page] = flags;
    bridge.passive_roe.completion_page_observed_at[page] = observed_at;
    bridge.passive_roe.completion_last_observed_at = observed_at;
end

local roe_message_types = {
    [690] = 'completed',
    [697] = 'progress',
    [704] = 'undertaken',
    [705] = 'limited_time_undertaken',
};

local function observe_roe_action_message(data)
    if (data == nil or #data < 0x1C) then
        return;
    end

    local message_id = bit.band(packet_read_u16(data, 0x18), 0x7FFF);
    if (message_id == 698) then
        for index = #bridge.passive_roe.pending_messages, 1, -1 do
            local pending = bridge.passive_roe.pending_messages[index];
            if (pending.event_type == 'progress' and pending.progress == nil) then
                pending.progress = packet_read_u32(data, 0x0C);
                pending.target = packet_read_u32(data, 0x10);
                break;
            end
        end
        return;
    end

    local event_type = roe_message_types[message_id];
    if (event_type == nil) then
        return;
    end

    local objective_id = packet_read_u32(data, 0x0C);
    if (objective_id < 0 or objective_id > 4095) then
        return;
    end

    bridge.passive_roe.pending_messages:append(T{
        objective_id = objective_id,
        message_id = message_id,
        event_type = event_type,
        received_at = os.time(),
    });
    while (#bridge.passive_roe.pending_messages > 20) do
        table.remove(bridge.passive_roe.pending_messages, 1);
    end
end

local function extract_roe_name(message)
    return message:match('following Records of Eminence objective:%s*["“]?([^\r\n"]-)[%."”]?%s*$')
        or message:match('Records of Eminence:%s*["“]?([^\r\n"]-)[%."”]?%s*$')
        or message:match('undertaken.-["“]([^"”]+)')
        or message:match('undertaken%s+the%s+limited.-["“]([^"”]+)');
end

local function observe_roe_text(message)
    local now = os.time();
    while (#bridge.passive_roe.pending_messages > 0
        and now - bridge.passive_roe.pending_messages[1].received_at > 5) do
        table.remove(bridge.passive_roe.pending_messages, 1);
    end

    message = clean_string(message)
        :gsub(string.char(0x1E) .. '.', '')
        :gsub(string.char(0x7F) .. '.', '')
        :gsub('[\r\n]+', ' ')
        :gsub('%s+', ' ');
    local is_progress_line = message:find('Progress:', 1, true) ~= nil;
    local is_name_line = message:find('Records of Eminence', 1, true) ~= nil
        or message:find('undertaken', 1, true) ~= nil;
    if (not is_name_line and not is_progress_line) then
        return;
    end

    local pending = nil;
    local pending_index = nil;
    for index, candidate in ipairs(bridge.passive_roe.pending_messages) do
        if ((is_name_line and clean_string(candidate.name) == '')
            or (not is_name_line
                and is_progress_line
                and candidate.event_type == 'progress'
                and clean_string(candidate.name) ~= '')) then
            pending = candidate;
            pending_index = index;
            break;
        end
    end
    if (pending == nil) then return; end

    local name = clean_string(extract_roe_name(message)):gsub('%.%s*$', '');
    local progress, target = message:match('Progress:%s*(%d+)%s*/%s*(%d+)');
    progress = tonumber(progress) or pending.progress;
    target = tonumber(target) or pending.target;
    if (#name > 0) then pending.name = name; end
    name = #name > 0 and name or clean_string(pending.name);
    local observed_at = os.date('!%Y-%m-%dT%H:%M:%SZ');
    local objective = bridge.passive_roe.objectives[pending.objective_id] or T{ };
    if (#name > 0) then objective.name = name; end
    if (target ~= nil) then objective.target = target; end
    objective.last_event_type = pending.event_type;
    objective.last_message_id = pending.message_id;
    objective.observed_at = observed_at;
    bridge.passive_roe.objectives[pending.objective_id] = objective;

    if (pending.event_type == 'progress' and progress == nil) then
        return;
    end

    bridge.passive_roe.events:append(T{
        objective_id = pending.objective_id,
        name = #name > 0 and name or objective.name,
        event_type = pending.event_type,
        message_id = pending.message_id,
        progress = progress,
        target = target,
        observed_at = observed_at,
        text = message,
    });
    while (#bridge.passive_roe.events > 50) do
        table.remove(bridge.passive_roe.events, 1);
    end
    table.remove(bridge.passive_roe.pending_messages, pending_index);
end

local function observe_runic_portal_packet(data)
    -- Incoming 0x034 layout: NPC id at 0x04, eight 32-bit menu parameters
    -- at 0x08, NPC index at 0x28, zone at 0x2A, and menu id at 0x2C.
    -- The Whitegate Runic Portal uses menu 101 and passes the registration
    -- mask as its second parameter.
    local zone_id = packet_read_u16(data, 0x2A);
    local menu_id = packet_read_u16(data, 0x2C);
    if (zone_id ~= 50 or menu_id ~= 101) then
        return;
    end

    local npc_index = packet_read_u16(data, 0x28);
    local entity = safe_read(function () return AshitaCore:GetMemoryManager():GetEntity(); end, nil);
    local npc_name = entity ~= nil and clean_string(safe_read(function () return entity:GetName(npc_index); end, '')) or '';
    if (npc_name:lower() ~= 'runic portal') then
        return;
    end

    local registration_mask = packet_read_u32(data, 0x0C);
    bridge.passive_runic_portals.mask = registration_mask;
    bridge.passive_runic_portals.npc_id = packet_read_u32(data, 0x04);
    bridge.passive_runic_portals.npc_index = npc_index;
    bridge.passive_runic_portals.npc_name = npc_name;
    bridge.passive_runic_portals.menu_id = menu_id;
    bridge.passive_runic_portals.observed_at = os.date('!%Y-%m-%dT%H:%M:%SZ');
end

ashita.events.register('packet_in', 'currency_observer_cb', function (e)
    local data = e.data or e.data_modified;
    if (data == nil) then
        return;
    end

    if (e.id == 0x055) then
        observe_key_item_packet(data);
        return;
    end

    if (e.id == 0x056) then
        observe_mission_packet(data);
        return;
    end

    if (e.id == 0x029) then
        observe_roe_action_message(data);
        return;
    end

    if (e.id == 0x034) then
        observe_runic_portal_packet(data);
        return;
    end

    if (e.id == 0x111) then
        observe_roe_active_packet(data);
        return;
    end

    if (e.id == 0x112) then
        observe_roe_completion_packet(data);
        return;
    end

    if (e.id == 0x110) then
        local sparks = safe_read(function () return struct.unpack('I', data, 0x05); end, nil);
        if (sparks ~= nil) then
            bridge.passive_currency.sparks = sparks;
            bridge.passive_currency.sparks_observed_at = os.date('!%Y-%m-%dT%H:%M:%SZ');
        end
        return;
    end

    if (e.id == 0x113) then
        local sparks = safe_read(function () return struct.unpack('I', data, 0x75); end, nil);
        local accolades = safe_read(function () return struct.unpack('I', data, 0xE5); end, nil);
        local observed_at = os.date('!%Y-%m-%dT%H:%M:%SZ');
        if (sparks ~= nil) then
            bridge.passive_currency.sparks = sparks;
            bridge.passive_currency.sparks_observed_at = observed_at;
        end
        if (accolades ~= nil) then
            bridge.passive_currency.unity_accolades = accolades;
            bridge.passive_currency.unity_accolades_observed_at = observed_at;
        end
        return;
    end

    if (e.id == 0x1A4) then
        observe_custom_currency_packet(e.data_modified or data);
    end
end);

ashita.events.register('text_in', 'roe_text_observer_cb', function (e)
    observe_roe_text(e.message or e.message_modified or '');
end);

ashita.events.register('load', 'load_cb', function ()
    start_server();
end);

ashita.events.register('unload', 'unload_cb', function ()
    close_server();
end);

ashita.events.register('command', 'command_cb', function (e)
    local args = e.command:args();
    if (#args == 0 or not args[1]:any('/amcp', '/ashitamcp')) then
        return;
    end

    e.blocked = true;

    if (#args == 1 or args[2]:any('help')) then
        print_help();
        return;
    end

    if (args[2]:any('status')) then
        local status = bridge.server ~= nil and 'listening' or 'stopped';
        log_info(('Status: %s on http://%s:%d, clients=%d, inventoryRequests=%d, stateRequests=%d, keyItemRequests=%d, endpointRequests=%d, lastInventoryRequest=%s, lastStateRequest=%s, lastKeyItemRequest=%s.'):fmt(
            status,
            bridge.host,
            bridge.port,
            #bridge.clients,
            bridge.inventory_requests,
            bridge.state_requests,
            bridge.key_item_requests,
            endpoint_request_total(),
            bridge.last_inventory_request or '-',
            bridge.last_state_request or '-',
            bridge.last_key_item_request or '-'));
        return;
    end

    if (args[2]:any('restart')) then
        close_server();
        start_server();
        return;
    end

    print_help();
end);

ashita.events.register('d3d_present', 'present_cb', function ()
    if (not bridge.enabled) then
        return;
    end

    if (bridge.server == nil and not start_server()) then
        return;
    end

    accept_clients();
    poll_clients();
end);
