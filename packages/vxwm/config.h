#pragma once
#include <X11/XF86keysym.h>

static const unsigned int borderpx  = 0;
static const unsigned int snap      = 0;
static const int showbar            = 1;
static const int topbar             = 1;
static const char *fonts[]          = { "JetBrainsMono Nerd Font:size=11" };
static const char dmenufont[]       = "JetBrainsMono Nerd Font:size=11";
#define COORDINATES_STYLE "[x%d y%d]"

static MAYBE_CONST char normbgcolor[]           = "#19120e";
static MAYBE_CONST char normbordercolor[]       = "#444444";
static MAYBE_CONST char normfgcolor[]           = "#c5c3c2";
static MAYBE_CONST char selfgcolor[]            = "#19120e";
static MAYBE_CONST char selbordercolor[]        = "#c9b890";
static MAYBE_CONST char selbgcolor[]            = "#c9b890";
static MAYBE_CONST char *colors[][3] = {
       [SchemeNorm] = { normfgcolor, normbgcolor, normbordercolor },
       [SchemeSel]  = { selfgcolor,  selbgcolor,  selbordercolor  },
};

#define CENTER_NEW_FLOATING_WINDOWS 1
#define NEW_FLOATING_WINDOWS_APPEAR_UNDER_CURSOR 0

#if GAPS
static const unsigned int gappx = 8;
#endif

#if BAR_HEIGHT
static const int user_bh = 26;
#endif

#if BAR_PADDING
static const int top_vertpad = 6;
static const int bottom_vertpad = 0;
static const int left_sidepad = 8;
static const int right_sidepad = 8;
#endif

#define BAR_CORNER_RADIUS 8

/* Nerd Font icons for bar buttons */
#define BTN_POWER     "\xef\x80\x91"  /* fa-power-off    U+F011 */
#define BTN_BLUETOOTH "\xef\x8a\x94"  /* fa-bluetooth    U+F294 */
#define BTN_SOUND     "\xef\x80\xa5"  /* fa-headphones   U+F025 */
#define BTN_VOLUME    "\xef\x80\xa8"  /* fa-volume-up    U+F028 */
#define BTN_NETWORK   "\xef\x87\xab"  /* fa-wifi         U+F1EB */

#define BAR_ALWAYS_ON_TOP 1

#if EXTERNAL_BARS
#define EXTERNAL_BARS_ALWAYS_ON_TOP 1
#endif

#if INFINITE_TAGS
#define PINNED_WINDOWS_ALWAYS_ON_TOP 1
#endif

static const char *tags[] = { "1", "2", "3", "4", "5", "6", "7", "8", "9" };

#if OCCUPIED_TAGS_DECORATION
static const char *occupiedtags[] = { "1+", "2+", "3+", "4+", "5+", "6+", "7+", "8+", "9+" };
#endif

#if INFINITE_TAGS
#define MOVE_CANVAS_STEP 120
#endif

#if INFINITE_TAGS && IT_SHOW_COORDINATES_IN_BAR
#define COORDINATES_DIVISOR 10
#endif

#if MOVE_RESIZE_WITH_KEYBOARD
#define MOVE_WITH_KEYBOARD_STEP 50
#define RESIZE_WITH_KEYBOARD_STEP 50
#endif

#if AUTOSTART
static const char *const autostart[] = {
	"st",
	NULL
};
#endif

static const Rule rules[] = {
	{ "Gimp",        NULL,    NULL,       0,            1,           -1 },
	{ "firefox",     NULL,    NULL,       0,            0,           -1 },
	{ "zen-twilight", NULL,   NULL,       0,            0,           -1 },
};

static const float mfact     = 0.55;
static const int nmaster     = 1;
static const int resizehints = 1;
static const int lockfullscreen = 1;
#if LOCK_MOVE_RESIZE_REFRESH_RATE
static const int refreshrate = 180;
#endif
static const Layout layouts[] = {
	{ "[]=",      tile },
	{ "><>",      NULL },
	{ "[M]",      monocle },
};

#define MODKEY Mod4Mask
#define ALTERNATE_MODKEY Mod1Mask

#define SCROLL_UP Button4
#define SCROLL_DOWN Button5

#define TAGKEYS(KEY,TAG) \
	{ MODKEY,                       KEY,      view,           {.ui = 1 << TAG} }, \
	{ MODKEY|ShiftMask,             KEY,      tag,            {.ui = 1 << TAG} }, \
	{ MODKEY|ControlMask,           KEY,      toggleview,     {.ui = 1 << TAG} }, \
	{ MODKEY|ControlMask|ShiftMask, KEY,      toggletag,      {.ui = 1 << TAG} },

#define SHCMD(cmd) { .v = (const char*[]){ "/bin/sh", "-c", cmd, NULL } }

static char dmenumon[2] = "0";
static const char *dmenucmd[]   = { "launcher", "drun", NULL };
static const char *clipcmd[]    = { "clipmanager", NULL };
static const char *filecmd[]    = { "thunar", NULL };
static const char *termcmd[]    = { "kitty", NULL };
static const char *browsercmd[] = { "zen-twilight", NULL };
static const char *lockcmd[]    = { "slock", NULL };
static const char *keyhelpcmd[] = { "vxwm-keybinds", NULL };
static const char *powercmd[]    = { "/bin/sh", "-c",
    "sel=$(printf 'Lock\\nSuspend\\nReboot\\nShutdown' | rofi -dmenu -p ' Power');"
    "case \"$sel\" in"
    " Shutdown) systemctl poweroff;;"
    " Reboot) systemctl reboot;;"
    " Suspend) systemctl suspend;;"
    " Lock) slock;;"
    "esac",
    NULL };
static const char *btcmd[]       = { "blueman-manager", NULL };
static const char *screenshotcmd[] = { "flameshot", "gui", NULL };
static const char *soundcmd[]    = { "pavucontrol", NULL };
static const char *volcmd_up[]   = { "wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "1%+", NULL };
static const char *volcmd_down[] = { "wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "1%-", NULL };
static const char *networkcmd[]  = { "/bin/sh", "-c",
    "kitty --title Network -e sh -c '"
    "ip -c addr show; echo; tailscale status 2>/dev/null; "
    "read -p \"Press Enter to close\"'",
    NULL };

#if ZOOM
static const char *zoomin[]   = { "vcompmgr", "-Z", "+0.15", NULL };
static const char *zoomout[]  = { "vcompmgr", "-Z", "-0.15", NULL };
static const char *zoomreset[] = { "vcompmgr", "-Z", "1", NULL };
#endif

static const Key keys[] = {
	/* Application launcher */
	{ MODKEY,                       XK_a,        spawn,                {.v = dmenucmd } },
	{ MODKEY,                       XK_space,    spawn,                {.v = dmenucmd } },
	{ MODKEY,                       XK_p,        spawn,                {.v = dmenucmd } },
	{ MODKEY,                       XK_v,        spawn,                {.v = clipcmd } },
	{ MODKEY,                       XK_e,        spawn,                {.v = filecmd } },
	/* Terminal */
	{ MODKEY,                       XK_Return,   spawn,                {.v = termcmd } },
	{ MODKEY,                       XK_t,        spawn,                {.v = browsercmd } },
	{ MODKEY|ShiftMask,             XK_Return,   spawn,                {.v = termcmd } },
	/* Kill client */
	{ MODKEY,                       XK_q,        killclient,           {0} },
	{ MODKEY|ShiftMask,             XK_c,        killclient,           {0} },
	{ MODKEY|Mod1Mask,              XK_F4,       killclient,           {0} },
	/* Quit WM */
	{ MODKEY,                       XK_Delete,   quit,                 {0} },
	{ MODKEY|ShiftMask,             XK_q,        quit,                 {0} },
	{ MODKEY,                       XK_BackSpace, quit,                {0} },
	/* Toggle floating */
	{ MODKEY,                       XK_w,        togglefloating,       {0} },
	{ MODKEY|ShiftMask,             XK_space,    togglefloating,       {0} },
	/* Fullscreen */
#if FULLSCREEN
	{ MODKEY|ShiftMask,             XK_f,        togglefullscr,        {0} },
	{ ALTERNATE_MODKEY,             XK_Return,   togglefullscr,        {0} },
#endif
	/* Lock screen */
	{ MODKEY|Mod1Mask,              XK_l,        spawn,                {.v = lockcmd } },
	/* Toggle bar */
	{ MODKEY,                       XK_b,        togglebar,            {0} },
	/* Keybind help */
	{ MODKEY,                       XK_slash,    spawn,                {.v = keyhelpcmd } },
	{ MODKEY|ShiftMask,             XK_question, spawn,                {.v = keyhelpcmd } },
	/* Focus stack (cycle windows forward/backward) */
	{ MODKEY,                       XK_Tab,      focusstack,           {.i = +1 } },
	{ MODKEY|ShiftMask,             XK_Tab,      focusstack,           {.i = -1 } },
	{ MODKEY|ShiftMask,             XK_j,        focusstack,           {.i = +1 } },
	{ MODKEY|ShiftMask,             XK_k,        focusstack,           {.i = -1 } },
	/* Directional focus */
#if DIRECTIONAL_FOCUS
	{ MODKEY,                       XK_Left,     focusdir,             {.i = 0 } },
	{ MODKEY,                       XK_Right,    focusdir,             {.i = 1 } },
	{ MODKEY,                       XK_Up,       focusdir,             {.i = 2 } },
	{ MODKEY,                       XK_Down,     focusdir,             {.i = 3 } },
	{ MODKEY,                       XK_h,        focusdir,             {.i = 0 } },
	{ MODKEY,                       XK_j,        focusdir,             {.i = 3 } },
	{ MODKEY,                       XK_k,        focusdir,             {.i = 2 } },
	{ MODKEY,                       XK_l,        focusdir,             {.i = 1 } },
	{ ALTERNATE_MODKEY,             XK_Left,     focusdir,             {.i = 0 } },
	{ ALTERNATE_MODKEY,             XK_Right,    focusdir,             {.i = 1 } },
	{ ALTERNATE_MODKEY,             XK_Up,       focusdir,             {.i = 2 } },
	{ ALTERNATE_MODKEY,             XK_Down,     focusdir,             {.i = 3 } },
#endif
	/* Move window in tiled layout */
#if DIRECTIONAL_MOVE
	{ MODKEY|ShiftMask|ControlMask, XK_Left,     movedir,              {.i = 0 } },
	{ MODKEY|ShiftMask|ControlMask, XK_Right,    movedir,              {.i = 1 } },
	{ MODKEY|ShiftMask|ControlMask, XK_Up,       movedir,              {.i = 2 } },
	{ MODKEY|ShiftMask|ControlMask, XK_Down,     movedir,              {.i = 3 } },
	{ MODKEY|ShiftMask|ControlMask, XK_h,        movedir,              {.i = 0 } },
	{ MODKEY|ShiftMask|ControlMask, XK_l,        movedir,              {.i = 1 } },
	{ MODKEY|ShiftMask|ControlMask, XK_k,        movedir,              {.i = 2 } },
	{ MODKEY|ShiftMask|ControlMask, XK_j,        movedir,              {.i = 3 } },
#endif
	/* Resize floating windows */
#if MOVE_RESIZE_WITH_KEYBOARD
	{ MODKEY|ControlMask,           XK_Down,     moveresize,           {.v = (int []){ 0, 0, 0, RESIZE_WITH_KEYBOARD_STEP }}},
	{ MODKEY|ControlMask,           XK_Up,       moveresize,           {.v = (int []){ 0, 0, 0, -RESIZE_WITH_KEYBOARD_STEP }}},
	{ MODKEY|ControlMask,           XK_Right,    moveresize,           {.v = (int []){ 0, 0, RESIZE_WITH_KEYBOARD_STEP, 0 }}},
	{ MODKEY|ControlMask,           XK_Left,     moveresize,           {.v = (int []){ 0, 0, -RESIZE_WITH_KEYBOARD_STEP, 0 }}},
#endif
	/* Master area adjustments */
	{ MODKEY|ControlMask,           XK_Return,   swapmaster,           {0} },
	{ MODKEY,                       XK_i,        incnmaster,           {.i = +1 } },
	{ MODKEY,                       XK_d,        incnmaster,           {.i = -1 } },
	{ MODKEY|ControlMask,           XK_h,        setmfact,             {.f = -0.05} },
	{ MODKEY|ControlMask,           XK_l,        setmfact,             {.f = +0.05} },
	/* Layout switching */
	{ MODKEY,                       XK_f,        setlayout,            {.v = &layouts[1]} },
	{ MODKEY|ControlMask,           XK_t,        setlayout,            {.v = &layouts[0]} },
	{ MODKEY,                       XK_m,        setlayout,            {.v = &layouts[2]} },
	{ MODKEY|ControlMask,           XK_space,    setlayout,            {0} },
	/* Tag / Workspace */
	{ MODKEY,                       XK_0,        view,                 {0} },
	{ MODKEY|ShiftMask,             XK_0,        tag,                  {.ui = ~0 } },
	TAGKEYS(                        XK_1,                              0)
	TAGKEYS(                        XK_2,                              1)
	TAGKEYS(                        XK_3,                              2)
	TAGKEYS(                        XK_4,                              3)
	TAGKEYS(                        XK_5,                              4)
	TAGKEYS(                        XK_6,                              5)
	TAGKEYS(                        XK_7,                              6)
	TAGKEYS(                        XK_8,                              7)
	TAGKEYS(                        XK_9,                              8)
	/* Monitor switching */
	{ MODKEY,                       XK_comma,    focusmon,             {.i = -1 } },
	{ MODKEY,                       XK_period,   focusmon,             {.i = +1 } },
	{ MODKEY|ShiftMask,             XK_comma,    tagmon,               {.i = -1 } },
	{ MODKEY|ShiftMask,             XK_period,   tagmon,               {.i = +1 } },
	/* Gaps */
#if GAPS
	{ MODKEY,                       XK_minus,    setgaps,              {.i = -1 } },
	{ MODKEY,                       XK_equal,    setgaps,              {.i = +1 } },
	{ MODKEY|ShiftMask,             XK_equal,    setgaps,              {.i = 0  } },
#endif
	/* Xresources */
#if XRDB
	{ MODKEY,                       XK_F5,       xrdb,                 {.v = NULL } },
#endif
	/* Infinite canvas */
#if INFINITE_TAGS
	{ MODKEY,                       XK_r,        homecanvas,           {0} },
	{ MODKEY|ShiftMask,             XK_Left,     movecanvas,           {.i = 0} },
	{ MODKEY|ShiftMask,             XK_Right,    movecanvas,           {.i = 1} },
	{ MODKEY|ShiftMask,             XK_Up,       movecanvas,           {.i = 2} },
	{ MODKEY|ShiftMask,             XK_Down,     movecanvas,           {.i = 3} },
	{ MODKEY|ShiftMask,             XK_d,        centerwindow,         {0} },
	{ MODKEY|ControlMask,           XK_z,        pinwindow,            {0} },
#endif
	/* Zoom */
#if ZOOM
	{ ALTERNATE_MODKEY,             XK_r,        spawn,                {.v = zoomreset } },
#endif
	/* Screenshot */
	{ MODKEY|ShiftMask,             XK_p,        spawn,                {.v = screenshotcmd } },
	/* Media keys */
	{ 0,                            XF86XK_AudioLowerVolume,  spawn,  {.v = volcmd_down } },
	{ 0,                            XF86XK_AudioRaiseVolume,  spawn,  {.v = volcmd_up } },
	{ 0,                            XF86XK_AudioMute,         spawn,  SHCMD("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle") },
	{ 0,                            XF86XK_AudioPlay,         spawn,  SHCMD("playerctl play-pause") },
	{ 0,                            XF86XK_AudioNext,         spawn,  SHCMD("playerctl next") },
	{ 0,                            XF86XK_AudioPrev,         spawn,  SHCMD("playerctl previous") },
	{ 0,                            XF86XK_MonBrightnessDown, spawn,  SHCMD("brightnessctl set 2%-") },
	{ 0,                            XF86XK_MonBrightnessUp,   spawn,  SHCMD("brightnessctl set +2%") },
	{ 0,                            XF86XK_AudioMicMute,      spawn,  SHCMD("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle") },
};

static const Button buttons[] = {
#if INFINITE_TAGS
	{ ClkRootWin,           MODKEY|ShiftMask,  Button1, movecanvasmouse,    {.f = 1.5 } },
	{ ClkClientWin,         MODKEY|ShiftMask,  Button1, movecanvasmouse,    {.f = 1.5 } },
	{ ClkRootWin,           0,                 Button1, movecanvasmouse,    {.f = 1.5 } },
#endif
#if ZOOM
	{ ClkRootWin,           MODKEY,            SCROLL_UP,   spawn,          {.v = zoomin } },
	{ ClkRootWin,           MODKEY,            SCROLL_DOWN, spawn,          {.v = zoomout } },
	{ ClkClientWin,         MODKEY,            SCROLL_UP,   spawn,          {.v = zoomin } },
	{ ClkClientWin,         MODKEY,            SCROLL_DOWN, spawn,          {.v = zoomout } },
#endif
	{ ClkLtSymbol,          0,                 Button1,     setlayout,      {0} },
	{ ClkLtSymbol,          0,                 Button3,     setlayout,      {.v = &layouts[2]} },
	{ ClkWinTitle,          0,                 Button2,     swapmaster,     {0} },
	{ ClkStatusText,        0,                 Button2,     spawn,          {.v = termcmd } },
	{ ClkBtnBluetooth,      0,                 Button1,     spawn,          {.v = btcmd } },
	{ ClkBtnVolume,         0,                 Button1,     spawn,          {.v = soundcmd } },
	{ ClkBtnVolume,         0,                 SCROLL_UP,   spawn,          {.v = volcmd_up } },
	{ ClkBtnVolume,         0,                 SCROLL_DOWN, spawn,          {.v = volcmd_down } },
	{ ClkBtnPower,          0,                 Button1,     spawn,          {.v = powercmd } },
	{ ClkClientWin,         MODKEY,            Button1,     movemouse,      {0} },
	{ ClkClientWin,         MODKEY,            Button2,     togglefloating, {0} },
	{ ClkClientWin,         MODKEY,            Button3,     resizemouse,    {0} },
	{ ClkTagBar,            0,                 Button1,     view,           {0} },
	{ ClkTagBar,            0,                 Button3,     toggleview,     {0} },
	{ ClkTagBar,            MODKEY,            Button1,     tag,            {0} },
	{ ClkTagBar,            MODKEY,            Button3,     toggletag,      {0} },
};
