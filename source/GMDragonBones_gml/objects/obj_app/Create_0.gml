// DRAGONBONES_RUN=autotest, film or quick (the flight), wallfilm or wallquick, inside or insidequick (bones, meshes, the game), -autotest on the command line, or ?autotest=1 in a browser. Without any: the demo.
mode = "";
if (os_browser == browser_not_a_browser) mode = environment_get_variable("DRAGONBONES_RUN");
for (var i = 0; i <= parameter_count(); i++) {
    if (string_pos("autotest", parameter_string(i)) > 0) mode = "autotest";
    if (string_pos("speedtest", parameter_string(i)) > 0) mode = "speed";
}
if (os_browser == browser_not_a_browser && file_exists("dragonbones_run.txt")) {   // phones: the test build carries this file
    var f = file_text_open_read("dragonbones_run.txt");
    mode = string_trim(file_text_read_string(f));
    file_text_close(f);
}
if (os_browser == browser_not_a_browser && environment_get_variable("DRAGONBONES_FILM") != "") mode = "clips";
demo_begin();
if (mode == "autotest" || mode == "wallfilm" || mode == "wallquick") demo_scene("wall");
if (mode == "autotest") test_begin();
