if (mode == "autotest") test_draw();
else if (mode == "film" || mode == "quick" || mode == "wallfilm" || mode == "wallquick") demo_film_draw(mode == "quick" || mode == "wallquick");
else {
    demo_screen();
    demo_draw();
}
