if (mode == "autotest") test_draw();
else if (mode == "clips") clip_draw();
else if (mode == "film" || mode == "quick" || mode == "wallfilm" || mode == "wallquick" || mode == "inside" || mode == "insidequick") demo_film_draw(string_pos("quick", mode) > 0);
else {
    demo_screen();
    demo_draw();
}
