-- Places in and around the Diamond Casino. Interiors, props, vault and doors are the game's own. Most positions inside were first worked
-- out by PappaNiels (github.com/PappaNiels/FiveM-Diamond-Casino-Heist), who shares them freely. Heights are the floor unless noted.
Casino = {
    interior = vector3(2488.348, -267.364, -71.646), -- the vault level
    centre = vector3(2510.0, -265.0, -65.0),
    range = 130.0,                                    -- further away than this is not in the casino

    planner = { at = vector4(723.4, -827.7, 23.7, 90.0), model = 'ig_lestercrest_3' },

    -- outside: the door and the keypad next to it. inside: where the crew arrives, and the way out again.
    entrances = {
        quiet = { door = vector4(993.17, 77.05, 80.0, 57.0), keypad = vector3(991.47, 76.80, 81.14), heading = 205.7,
            inside = { vector3(2542.56, -213.34, -59.7), vector3(2541.23, -214.05, -59.7), vector3(2541.78, -211.91, -59.7), vector3(2540.67, -212.82, -59.7) } },
        loud = { door = vector4(978.78, 18.64, 80.0, 57.0), keypad = vector3(978.39, 19.83, 81.13), heading = 90.0,
            inside = { vector3(2548.33, -270.06, -59.7), vector3(2548.33, -268.77, -59.7), vector3(2549.77, -270.06, -59.7), vector3(2549.77, -268.77, -59.7) } },
    },

    -- The lift between the staff area and the basement. The stairs next to it work too.
    lift = { up = vector4(2520.97, -279.37, -59.7, 270.0), down = vector4(2524.24, -281.16, -71.7, 90.0) },

    -- The two security doors in front of the vault: door leaves, and a keypad on each side.
    mantrap = {
        { doors = { { 'ch_prop_ch_tunnel_door_01_l', vector3(2464.183, -278.2036, -71.6943) }, { 'ch_prop_ch_tunnel_door_01_r', vector3(2464.183, -280.2885, -71.6943) } },
            pads = { vector3(2464.828, -282.2930, -70.4072), vector3(2464.845, -276.1607, -70.4072) } },
        { doors = { { 'ch_prop_ch_tunnel_door_01_l', vector3(2492.280, -237.4592, -71.7386) }, { 'ch_prop_ch_tunnel_door_01_r', vector3(2492.280, -239.5440, -71.7386) } },
            pads = { vector3(2492.825, -241.5286, -70.4072), vector3(2492.829, -235.4994, -70.4072) } },
    },

    vaultDoor = { model = 'ch_prop_ch_vaultdoor01x', pos = vector3(2504.961, -240.3102, -70.07), closed = 90.0, open = 175.0,
        locks = { vector3(2504.5, -236.85, -70.74), vector3(2504.5, -239.98, -70.71) },     -- where you stand
        drill = { vector3(2505.1, -237.62, -70.425), vector3(2504.97, -239.35, -70.425) } }, -- origin of the drill animation

    -- The gates inside the vault: door, keypad.
    gates = {
        { 'ch_prop_ch_vault_slide_door_lrg', vector3(2519.962, -226.0072, -71.74234), vector3(2519.80, -226.47, -70.40) },
        { 'ch_prop_ch_vault_slide_door_lrg', vector3(2533.560, -239.6175, -71.74234), vector3(2533.10, -237.28, -70.40) },
        { 'ch_prop_ch_vault_slide_door_lrg', vector3(2519.938, -251.0496, -71.74234), vector3(2519.72, -250.60, -70.40) },
        { 'ch_prop_ch_vault_slide_door_sm', vector3(2514.195, -222.1348, -71.74234), vector3(2514.85, -223.50, -70.40) },
        { 'ch_prop_ch_vault_slide_door_sm', vector3(2536.185, -232.2094, -71.74234), vector3(2536.07, -232.34, -70.40) },
        { 'ch_prop_ch_vault_slide_door_sm', vector3(2536.184, -244.8697, -71.74234), vector3(2536.06, -244.72, -70.40) },
        { 'ch_prop_ch_vault_slide_door_sm', vector3(2514.696, -253.6722, -71.74234), vector3(2514.85, -253.55, -70.40) },
    },
    vault = { centre = vector3(2521.0, -238.5, -70.74), radius = 24.0, x = 2506.0 }, -- the vault begins behind this x

    -- Two ways the trolleys can stand.
    trolleys = {
        { vector4(2527.569, -235.688, -71.743, 117.08), vector4(2523.882, -245.283, -71.743, 22.55), vector4(2518.748, -237.312, -71.743, 59.45), vector4(2513.519, -225.523, -71.743, 321.67),
            vector4(2522.047, -222.247, -71.743, 172.0), vector4(2534.379, -231.074, -71.743, 319.02), vector4(2532.427, -245.743, -71.743, 222.48), vector4(2516.409, -252.186, -71.743, 180.0) },
        { vector4(2527.569, -235.688, -71.743, 117.08), vector4(2523.882, -245.283, -71.743, 22.55), vector4(2506.030, -229.869, -71.743, 325.98), vector4(2527.599, -224.063, -71.743, 245.31),
            vector4(2531.936, -251.450, -71.743, 335.88), vector4(2528.151, -249.922, -71.743, 220.06), vector4(2516.409, -252.186, -71.743, 0.0), vector4(2505.547, -245.550, -71.743, 210.65) },
    },
    trolleyModels = { -- full trolleys, and what the hand takes out of them
        cash = { 'ch_prop_ch_cash_trolly_01a', 'hei_prop_heist_cash_pile' },
        gold = { 'ch_prop_gold_trolly_01a', 'ch_prop_gold_bar_01a' },
        diamonds = { 'ch_prop_diamond_trolly_01a', 'ch_prop_vault_dimaondbox_01a' },
    },
    gas = { { vector3(2521.0, -226.2, -71.7), 0.0 }, { vector3(2533.4, -238.5, -71.7), 90.0 }, { vector3(2521.0, -250.9, -71.7), 0.0 } },

    -- Guards: model, then the points they walk between. One point with a heading: they stand there.
    guards = {
        { 's_m_y_westsec_02', { vector3(2504.27, -275.15, -59.7), vector3(2521.94, -275.69, -59.7), vector3(2509.05, -283.30, -59.7) } },
        { 's_m_y_westsec_02', { vector3(2532.07, -268.82, -59.7), vector3(2541.72, -279.02, -59.7), vector3(2541.51, -290.50, -59.7), vector3(2504.21, -291.23, -59.7), vector3(2541.51, -290.50, -59.7), vector3(2541.72, -279.02, -59.7) } },
        { 's_m_m_highsec_03', { vector4(2530.33, -279.09, -59.7, 92.0) } },
        { 's_m_m_highsec_03', { vector4(2538.10, -278.06, -59.7, 268.0) } },
        { 's_m_y_westsec_02', { vector4(2523.76, -269.03, -59.7, 208.0) } },
        { 's_m_y_westsec_02', { vector4(2532.96, -286.37, -59.7, 157.6) } },
        { 's_m_y_westsec_02', { vector4(2532.41, -287.82, -59.7, 328.0) } },
        { 's_m_m_highsec_03', { vector3(2487.84, -275.14, -71.7), vector3(2480.99, -273.13, -71.7) } },
        { 's_m_m_highsec_03', { vector3(2467.97, -267.99, -71.7), vector3(2472.53, -270.24, -71.7) } },
        { 's_m_y_westsec_02', { vector3(2477.85, -270.57, -71.7), vector3(2518.00, -281.00, -71.7), vector3(2477.79, -279.78, -71.7) } },
        { 's_m_y_westsec_02', { vector4(2491.90, -262.01, -71.7, 145.0) } },
    },
    -- Where reinforcements come from: in the basement, then upstairs.
    reinforcements = {
        { vector3(2486.44, -286.64, -71.7), vector3(2479.62, -266.24, -71.7), vector3(2487.74, -259.04, -71.7), vector3(2467.45, -267.83, -71.7), vector3(2534.01, -276.96, -71.7), vector3(2534.01, -281.00, -71.7) },
        { vector3(2526.38, -261.33, -59.7), vector3(2543.86, -266.57, -59.7), vector3(2530.79, -301.04, -59.7), vector3(2516.34, -300.83, -59.7), vector3(2502.25, -270.98, -59.7), vector3(2526.55, -283.29, -59.7) },
    },

    -- Where the buyer waits. One is picked for each heist.
    buyers = {
        vector3(-1167.42, -1748.52, 3.95), vector3(-591.08, -2360.05, 13.16), vector3(1158.75, -2648.28, 8.56), vector3(-3157.33, 1071.27, 20.01), vector3(-1155.52, 2673.17, 17.43),
        vector3(2088.96, 4771.23, 40.56), vector3(-2072.75, 4566.80, 2.0), vector3(-598.56, 5306.08, 69.55), vector3(557.93, 6667.02, 9.27),
    },
}
