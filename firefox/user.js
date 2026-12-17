// Enable userChrome.css and userContent.css for Catppuccin Mocha theme
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
user_pref("browser.tabs.allow_transparent_browser", false);
user_pref("svg.context-properties.content.enabled", true);

// Force Dark Mode in Firefox so Catppuccin Mocha stays readable during the day
user_pref("layout.css.prefers-color-scheme.content-override", 0);
user_pref("ui.systemUsesDarkTheme", 1);

// JetBrainsMono Nerd Font everywhere
user_pref("font.name.monospace.x-western", "JetBrainsMono Nerd Font Mono");
user_pref("font.name.sans-serif.x-western", "JetBrainsMono Nerd Font");
user_pref("font.name.serif.x-western", "JetBrainsMono Nerd Font");
