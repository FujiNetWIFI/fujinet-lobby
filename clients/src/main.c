
/**
 * @brief   Lobby program for #FujiNet
 * @author  Thomas Cherryhomes, Eric Carr
 * @email   thom dot cherryhomes at gmail dot com,  eric dot carr at gmail dot com
 * @license gpl v. 3
 */

#include <stdlib.h>
#include <stdint.h>
#include <stdbool.h>
#include <conio.h>
#include <string.h>

#include <fujinet-fuji.h>
#include <fujinet-network.h>

#ifdef __ADAM__
#include <eos.h>
#include <smartkeys.h>
#include <video/tms99x8.h>
#endif

#ifdef __ATARI5200__
#include <fujinet-atari5200.h>
#endif

#ifdef __ATARI7800__
#include <fujinet-atari7800.h>
#endif

#include "platform.h"
#include "io.h"
#include "qr.h"

#define CREATOR_ID 0x0001 /* FUJINET  */
#define APP_ID     0x01   /* LOBBY    */
#define KEY_ID     0x00   /* USERNAME */

#ifndef LOBBY_ENDPOINT // -DLOBBY_ENDPOINT=... points a test build at another lobby
#define LOBBY_ENDPOINT "N:https://lobby.fujinet.online/games"
#endif
#define LOBBY_QA_ENDPOINT "N:https://qalobby.fujinet.online/games"

//#define LOBBY_ENDPOINT "N:http://localhost:8080/games"

// Common defines. Undef and redefine for specific platform below
#define LIST_Y 4 // First row of the list, below its heading and divider
#define MAX_LIST_ITEMS 23 // Records the lobby buffer holds
// Rows between the list heading and the panel, but no more than the buffer holds
#define MAX_PAGE_SIZE  (BOTTOM_PANEL_Y-1-LIST_Y > MAX_LIST_ITEMS ? MAX_LIST_ITEMS : BOTTOM_PANEL_Y-1-LIST_Y)
#define BACK_KEY "ESC"
#define SCREEN_WIDTH 40
#define BOTTOM_PANEL_ROWS 3
#define PANEL_SPACER "--------"
#define FUJI_HOST_SLOT_COUNT 8
#define FUJI_DEVICE_SLOT_COUNT 8
#define BOOT_DEVICE_SLOT 0 // Device slot the client is mounted to and booted from
#define BOTTOM_PANEL_Y (screen_height-BOTTOM_PANEL_ROWS)
#define BOTTOM_PANEL_LEN SCREEN_WIDTH*BOTTOM_PANEL_ROWS
#define MOUNTING "Mounting"
#define COLD_BOOT reboot()


HostSlot host_slots[FUJI_HOST_SLOT_COUNT];
DeviceSlot device_slots[FUJI_DEVICE_SLOT_COUNT];

// Set the platform send to the lobby server based on the platform specified in the makefile

#ifdef __ATARI__
  #define PLATFORM "atari"
  #define ACTION_VERB ", press"
  #define BOOT_KEY "RETURN"
  #define BOOT_WORD "play"
  #define BACKGROUND_COLOR 0x90
  #define FOREGROUND_COLOR 0xff
#endif

#ifdef __ATARI5200__
  #define PLATFORM "atari5200"
  #define ACTION_VERB ", press"
  #define BOOT_KEY "FIRE"
  #define BOOT_WORD "play"
  #undef BACK_KEY
  #define BACK_KEY "*"
  #define CONTINUE_KEY "#"
  #define BACKGROUND_COLOR 0x94 /* CONFIG's blue */
  #define FOREGROUND_COLOR 0x0C
  // Leave through the cartridge: it swaps CONFIG back in
  #define NO_CONFIG_BOOT
  #undef COLD_BOOT
  #define COLD_BOOT fuji_a5200_config()
#endif

#ifdef __ATARI7800__
  #define PLATFORM "atari7800"
  #define ACTION_VERB ", press"
  #define BOOT_KEY "FIRE"
  #define BOOT_WORD "play"
  #undef BACK_KEY
  #define BACK_KEY "RESET"
  #define CONTINUE_KEY "FIRE"
  // Leave through the cartridge: it swaps CONFIG back in
  #define NO_CONFIG_BOOT
  #undef COLD_BOOT
  #define COLD_BOOT fuji_a7800_config()
#endif

#ifdef __APPLE2__
  #define PLATFORM "apple2"
  #define ACTION_VERB ", press"
  #define BOOT_KEY "RETURN"
  #define BOOT_WORD "boot"
#endif

#ifdef _CMOC_VERSION_
#define ACTION_VERB ", press"
#define BOOT_KEY "ENTER"
#define PLATFORM "coco"
#define BOOT_WORD "play"
#undef BACK_KEY
#define BACK_KEY "BREAK"
#undef SCREEN_WIDTH
#define SCREEN_WIDTH 42
#define FRAMED 1
#undef BOTTOM_PANEL_ROWS
#define BOTTOM_PANEL_ROWS 2
#define CH_ESC 0x03
#undef COLD_BOOT
#define COLD_BOOT coldStart()

#endif

#ifdef __C64__
  #define PLATFORM "c64"
  #define BACKGROUND_COLOR 6
  #define FOREGROUND_COLOR 1
  #define ACTION_VERB ", press"
  #define BOOT_KEY "RETURN"
  #define BOOT_WORD "play"
#endif

#ifdef __ADAM__
  #define PLATFORM "adam"
  #define ACTION_VERB ", press"
  #define BOOT_KEY "RETURN"
  #define BOOT_WORD "play"
  #undef SCREEN_WIDTH
  #define SCREEN_WIDTH 32
  #define CH_ESC 0x1B
  #undef COLD_BOOT
  #define COLD_BOOT eos_init()
  // GRAPHICS II attribute bytes, (fg << 4) | bg
  #define HEADER_ATTR   0xFD   /* white on magenta */
  #define BACKDROP_ATTR 0x17   /* black on cyan, CONFIG's backdrop */
#endif

#ifdef __TRS80M2__
  #define PLATFORM "model2"
  #define ACTION_VERB ", press"
  #define BOOT_KEY "ENTER"
  #define BOOT_WORD "play"
  #undef SCREEN_WIDTH
  #define SCREEN_WIDTH 80
  #define FRAMED 1
  #define CH_ESC 0x1B
  // fuji_set_boot_mode(0) would mount the MS-DOS CONFIG: one RS-232 image
  #define NO_CONFIG_BOOT
  #undef COLD_BOOT
  #define COLD_BOOT quit()
#endif

#ifdef __MSX__
  #define PLATFORM "msx"
  #define ACTION_VERB ", press"
  #define BOOT_KEY "RETURN"
  #define BOOT_WORD "play"
  #undef SCREEN_WIDTH
  #define SCREEN_WIDTH 32
  #define CH_ESC 0x1B
  // CONFIG's card (msx/conio.c): the welcome on row 0, its title tab on row
  // 1, the headings on row 2, the list under them and its bottom edge on row 19. The status lines and
  // the function key menu below it are CONFIG's too.
  #define TITLE_IN_FRAME
  #undef LIST_Y
  #define LIST_Y 3
  #define HEADER_Y 2
  #define NO_RULE
  #undef MAX_PAGE_SIZE
  #define MAX_PAGE_SIZE 16
  #define QA_NOTE_Y 17
  #define QA_NOTE_2_Y 18
  #define QA_NOTE_1 "QA is for testing new games"
  #define QA_NOTE_2 "lobby.fujinet.online/docs"
  #define PANEL_X(msg) ((SCREEN_WIDTH - strlen(msg)) / 2)
  // CONFIG is the cartridge's own ROM: switch back to it and restart
  #define NO_CONFIG_BOOT
  #undef COLD_BOOT
  #define COLD_BOOT fuji_set_cart_mode(MSX_CART_MODE_CONFIG)
#endif

#ifdef __PMD85__
  #define PLATFORM "pmd85"
  #define ACTION_VERB ", press"
  #define BOOT_KEY "EOL"
  #define CONTINUE_KEY "EOL"
  #define BOOT_WORD "play"
  #undef BACK_KEY
  #define BACK_KEY "K0"
  #define CH_ESC 0x1B
  // Disk, disk, tape and ROM module; the monitor boots the ROM module, as CONFIG's quick boot does
  #undef FUJI_DEVICE_SLOT_COUNT
  #define FUJI_DEVICE_SLOT_COUNT 4
  #undef BOOT_DEVICE_SLOT
  #define BOOT_DEVICE_SLOT (FUJI_DEVICE_SLOT_COUNT-1)
#endif

#ifdef __SPECTRUM__
  #define PLATFORM "spectrum"
  #define ACTION_VERB ", press"
  #define BOOT_KEY "ENTER"
  #define CONTINUE_KEY "ENTER"
  #define BOOT_WORD "play"
  #undef BACK_KEY
  #define BACK_KEY "BREAK"
  #undef SCREEN_WIDTH
  #define SCREEN_WIDTH 32
  #define CH_ESC KEY_BREAK
  // CONFIG's screen (zxspectrum/conio.c): the title bar on row 0, the list's
  // divider on row 1 with the list under it, a divider on row 18, the panel
  // on rows 19-22 and the status bar on row 23
  #define TITLE_IN_FRAME
  #undef LIST_Y
  #define LIST_Y 2
  #define HEADER_Y 1
  #define NO_RULE
  #undef BOTTOM_PANEL_ROWS
  #define BOTTOM_PANEL_ROWS 4
  #define QA_NOTE_Y (BOTTOM_PANEL_Y-3)
  #define QA_NOTE_2_Y (BOTTOM_PANEL_Y-2)
  #define QA_NOTE_1 "QA is for testing new games"
  #define QA_NOTE_2 "lobby.fujinet.online/docs"
  #define PANEL_X(msg) 1
  #define ELLIPSIS_WIDTH 30
  // The Go desktop starts a tape inside the mount, so the server goes first
  #define APPKEY_BEFORE_MOUNT
  // The card boots only cartridges: reboot() says so and returns
  #define REBOOT_MAY_RETURN
  // CONFIG is the card's: it resets the Spectrum into it
  #define NO_CONFIG_BOOT
  #undef COLD_BOOT
  #define COLD_BOOT zx_config()
#endif

#ifdef BUILD_MSDOS
  #define PLATFORM "msdos"
  #define ACTION_VERB ", press"
  #define BOOT_KEY "ENTER"
  #define BOOT_WORD "play"
  #define CH_ESC 0x1B
  #define LIST_X 1
#elif defined(FRAMED)
  #define LIST_X 1
#elif defined(__MSX__)
  #define LIST_X 2 // the bar's pill caps go in the columns either side
#elif defined(__SPECTRUM__)
  #define LIST_X 1 // CONFIG's text starts there
#else
  #define LIST_X 0
#endif
#define LIST_W (SCREEN_WIDTH - 2 * LIST_X)

#ifdef FRAMED
  #define FOOTER_X LIST_X
  #define ELLIPSIS_WIDTH LIST_W
  #define CLEAR_BOTTOM_PANEL do { uint8_t _r; \
      for (_r = BOTTOM_PANEL_Y; _r < screen_height; _r++) cclearxy(LIST_X, _r, LIST_W); \
    } while (0)
#else
  #define FOOTER_X 0
  #ifndef ELLIPSIS_WIDTH
    #define ELLIPSIS_WIDTH SCREEN_WIDTH
  #endif
  #define CLEAR_BOTTOM_PANEL cclearxy(0, BOTTOM_PANEL_Y, BOTTOM_PANEL_LEN)
#endif

#ifdef __VIC20__
  #define PLATFORM "vic20"
  #undef SCREEN_WIDTH
  #define SCREEN_WIDTH 22
#endif


#ifndef CONTINUE_KEY
  #define CONTINUE_KEY "RETURN"
#endif

#ifdef FRAMED
  #define TITLE_IN_FRAME
#endif
#ifndef HEADER_Y
  #define HEADER_Y (LIST_Y-2)
#endif
#ifndef QA_NOTE_Y
  #define QA_NOTE_Y (BOTTOM_PANEL_Y-3)
  #define QA_NOTE_2_Y (BOTTOM_PANEL_Y-2)
  #define QA_NOTE_1 "QA mode is for testing new games"
  #define QA_NOTE_2 "Visit: LOBBY.FUJINET.ONLINE/DOCS"
#endif
#ifndef PANEL_X
  #define PANEL_X(msg) FOOTER_X
#endif

// gotoxy + c* saves a little space
#define cputsxy(x,y,s) do { gotoxy(x,y); cputs(s); } while (0)
#define cputcxy(x,y,c) do { gotoxy(x,y); cputc(c); } while (0)
#define cclearxy(x,y,c) do { gotoxy(x,y); cclear(c); } while (0)

// The 7800, MSX and Spectrum give each kind of text its own colour (<platform>/conio.c)
#if defined(__ATARI7800__) || defined(__MSX__) || defined(__SPECTRUM__)
  #define ROLE(r) textcolor(r)
#else
  #define ROLE(r)
#endif

// CONFIG draws the Adam's title row white on dark blue over black-on-white content
#ifdef __ADAM__
  #define TITLE_COLOR(on) adam_set_normal((on) ? WHITE : BLACK, (on) ? BLUE : WHITE)
#elif defined(__ATARI7800__)
  #define TITLE_COLOR(on) ROLE((on) ? R_TITLE : R_TEXT)
#else
  #define TITLE_COLOR(on)
#endif

char username[66];

char buf[128];         // Temporary buffer use
uint8_t page_size;     // Active page size
uint8_t qa_mode=0;     // Toggles the lobby endpoint (Prod vs QA)
uint8_t page=0;        // Current page
bool more_pages;       // True if should check for more pages
int8_t selected = 0;   // Currently selected game or server

bool in_game;          // False when listing games, true when listing one game's servers
uint8_t game_type;     // Appkey of the game whose servers are listed
char game_name[17];    // Name of the game whose servers are listed
uint8_t game_page;     // Games list page and selection to return to
int8_t game_selected;

uint8_t screen_height;

#ifdef _CMOC_VERSION_
char loading_name[17];   // Set by mount(), consumed by reboot() in coco/platform.c
#endif

#ifdef __WATCOMC__
#pragma pack(push, 1)
#endif
typedef struct { // 19 bytes, /games
  uint8_t game_type;
  char game[17];
  uint8_t players;
} GameDetails;

typedef struct { // 36 bytes, /games/{game}
  uint8_t id;
  char server[33];
  uint8_t max_players;
  uint8_t players;
} ServerDetails;

typedef struct { // 130 bytes, /games/{game}/{server}
  char url[65];
  char client_url[65];
} InstanceDetails;
#ifdef __WATCOMC__
#pragma pack(pop)
#endif

typedef struct {
  uint8_t count;
  uint8_t reserved_for_future_1;
  uint8_t reserved_for_future_2;
  uint8_t data[MAX_LIST_ITEMS*sizeof(ServerDetails)];
} LobbyResponse;

LobbyResponse lobby;

// The records in lobby, depending on which list was read. The join urls have
// no header, so are read over the whole response.
#define GAMES    ((GameDetails*)lobby.data)
#define SERVERS  ((ServerDetails*)lobby.data)
#define INSTANCE (*(InstanceDetails*)&lobby)

void pause(void) {
  ROLE(R_HINT);
  cputs("\r\nPress ");
  revers(1);
  cputs(CONTINUE_KEY);
  revers(0);
  cputs(" to continue.");
  cgetc();
}

#ifdef __ADAM__
// The Adam's bottom panel is the SmartKeys strip. smartkeys_status() redraws
// the whole status area from one string, so the text so far is kept here.
static char panel_buf[96];

static void panel_add(const char *msg)
{
  char *d = panel_buf + strlen(panel_buf);

  // smartkeys_puts() takes \n but would draw \r as a glyph
  while (*msg && (d - panel_buf) < (int)sizeof(panel_buf) - 1) {
    if (*msg != '\r')
      *d++ = *msg;
    msg++;
  }
  *d = 0;
  smartkeys_status(panel_buf);
}
#endif

void panel_clear(void)
{
#ifdef __ADAM__
  panel_buf[0] = 0;
  // smartkeys_status() never erases; redisplaying with no keycaps does
  smartkeys_display(NULL,NULL,NULL,NULL,NULL,NULL);
#else
  CLEAR_BOTTOM_PANEL;
#endif
}

/// @brief Clear the panel and write msg on its row (the Adam's status area has no rows)
void panel_status(uint8_t row, const char *msg)
{
  panel_clear();
#ifdef __ADAM__
  (void)row;
  panel_add("  ");
  panel_add(msg);
#else
  cputsxy(PANEL_X(msg),BOTTOM_PANEL_Y+row,msg);
#endif
}

/// @brief Write msg on another panel row without clearing
void panel_line(uint8_t row, const char *msg)
{
#ifdef __ADAM__
  (void)row;
  panel_add("\n  ");
  panel_add(msg);
#else
  cputsxy(PANEL_X(msg),BOTTOM_PANEL_Y+row,msg);
#endif
}

void panel_append(const char *msg)
{
#ifdef __ADAM__
  panel_add(msg);
#else
  cputs(msg);
#endif
}

/**
 * @brief The initial banner
 */
void banner(void) {
  uint8_t j;
  clrscr();

#if defined(BUILD_MSDOS)
  draw_box(0, 0, SCREEN_WIDTH, BOTTOM_PANEL_Y);
#elif defined(__ADAM__) || defined(__ATARI7800__)
  TITLE_COLOR(1);
  cclearxy(0,0,SCREEN_WIDTH);
#elif defined(FRAMED)
  draw_frame(qa_mode ? "## QA MODE ##" : "#FUJINET GAME LOBBY", username, BOTTOM_PANEL_Y-1);
#elif defined(__SPECTRUM__)
  zx_frame(qa_mode, username, qa_mode ? LOBBY_QA_ENDPOINT : LOBBY_ENDPOINT);
#elif defined(__MSX__)
  msx_card(in_game ? game_name : "Games");
  ROLE(R_TEXT);
  cputsxy(1,0,"Welcome, ");
  cputs(username);
#endif
  
#ifndef TITLE_IN_FRAME
  gotoxy(LIST_X, 0);
  if (qa_mode)
    cputs("## QA MODE ##");
  else
    cputs("#FUJINET GAME LOBBY");
  TITLE_COLOR(0);
#endif
}

/**
 * @brief Put the lobby url for the current level in buf: the games list, a game's
 * servers, or (with server set) the urls to join that server
 */
void lobby_url(bool server) {
  strcpy(buf, qa_mode ? LOBBY_QA_ENDPOINT : LOBBY_ENDPOINT);
  if (in_game) {
    strcat(buf, "/");
    itoa(game_type, buf+strlen(buf), 10);
  }
  if (server) {
    strcat(buf, "/");
    itoa(SERVERS[selected].id, buf+strlen(buf), 10);
  }
  strcat(buf, "?bin=1&platform=" PLATFORM);
}

void display_list(int8_t old_selected) {
  unsigned char j;
  char *name;
#ifdef __MSX__
  uint8_t room;
#endif

  if (old_selected<0)
  {
#ifdef __SPECTRUM__
    zx_list_head(in_game ? game_name : "Games", in_game ? "Players" : "Online");
#else
#ifdef __MSX__
    name = in_game ? "Table" : "Game";
#else
    name = in_game ? game_name : "GAME";
#endif
#ifdef FRAMED
    setBoldMode(TRUE);
#endif
    ROLE(R_HEAD);
    cputsxy(LIST_X,HEADER_Y,name);
#ifdef __MSX__
    if (in_game) {
      cclear(LIST_W-7-strlen(name));
      cputs("Players");
    } else {
      cclear(LIST_W-14-strlen(name));
      cputs("Players online");
    }
#else
    if (in_game) {
      cclear(LIST_W-7-strlen(name));
      cputs("PLAYERS");
    } else {
      cclear(LIST_W-14-strlen(name));
      cputs("PLAYERS ONLINE");
    }
#endif
#ifndef NO_RULE
    ROLE(R_RULE);
    gotoxy(LIST_X,LIST_Y-1);
    for(j=0;j<LIST_W;j++)
      cputc('-');
#endif
#ifdef FRAMED
    setBoldMode(FALSE);
#endif
#ifdef __ADAM__
    vdp_vfill(MODE2_ATTR + ((unsigned int)(LIST_Y-2) << 8), HEADER_ATTR, 256);
#endif
#endif /* __SPECTRUM__ */
  }

#ifdef HIGHLIGHT_ROW
  // Just moving the selection: move the bar instead of reprinting the items
  if (old_selected>=0) {
    if (lobby.count) {
      highlight_row(LIST_X,LIST_Y+old_selected,LIST_W);
      highlight_row(LIST_X,LIST_Y+selected,LIST_W);
    }
    return;
  }
#endif

  for (j=0;j<lobby.count;j++)
  {
    // If just moving the selection, only redraw the old and new item
    if (old_selected>=0 && j != old_selected && j != selected)
      continue;

    if (in_game) {
      name = SERVERS[j].server;
      itoa(SERVERS[j].players, buf, 10);
      strcat(buf, "/");
      itoa(SERVERS[j].max_players, buf+strlen(buf), 10);
    } else {
      name = GAMES[j].game;
      itoa(GAMES[j].players, buf, 10);
    }

#ifdef __SPECTRUM__
    // The selected name scrolls when it is longer than its room
    zx_list_row(LIST_X, LIST_Y+j, LIST_W, in_game, name, buf, j == selected);
#else
#ifdef __MSX__
    // A server name can be longer than the card is wide. The list is fetched
    // again before it is drawn again, so cut it where it is.
    room = LIST_W - in_game - 1 - strlen(buf);
    if (strlen(name) > room)
      name[room] = 0;
#endif

    // Show the selected item in reverse
    // Printing full space to overwrite the existing item, a bit convoluted but
    // prevents flickering.
#ifndef HIGHLIGHT_ROW
    revers(j == selected ? 1 : 0);
#endif
    ROLE(R_NAME);
    gotoxy(LIST_X,LIST_Y+j);
    // Servers are indented under their game's heading
    if (in_game)
      cputc(' ');
    cputs(name);
    cclear(LIST_W-in_game-strlen(name)-strlen(buf));
    ROLE(R_COUNT);
    cputs((char *)buf);
#endif /* __SPECTRUM__ */
  }

#ifdef __MSX__
  // CONFIG's pill caps either side of the selection (row 0 hides them)
  msx_bar(lobby.count ? LIST_Y+selected : 0);
#endif

  // Reset cursor and reverse
  revers(0);
  ROLE(R_TEXT);

#ifdef HIGHLIGHT_ROW
  // The items were printed normal; put the bar on the selected one
  if (selected >= 0 && selected < lobby.count)
    highlight_row(LIST_X,LIST_Y+selected,LIST_W);
#endif

  if (old_selected>=0)
    return;

  // Clear rows left over from a longer list
  for (;j<page_size;j++)
    cclearxy(LIST_X,LIST_Y+j,LIST_W);

#ifdef __ADAM__
  // Rows under the list go back to the backdrop, so the white ends with the list
  vdp_vfill(MODE2_ATTR + ((unsigned int)(LIST_Y+lobby.count) << 8), BACKDROP_ATTR,
            (unsigned int)(BOTTOM_PANEL_Y-LIST_Y-lobby.count) << 8);

  // The status area beside keycaps IV-VI is about 128px of proportional font
  panel_clear();
  smartkeys_display(NULL,NULL,NULL," REFRESH"," QA MODE",
                    lobby.count>0 ? (in_game ? "  PLAY" : "  VIEW") : NULL);
  panel_add("  [R]efresh list  [Q]A\n");
  panel_add(in_game ? "  [ESC] back  [C]hange name" : "  [C]hange name");
#else
  CLEAR_BOTTOM_PANEL;
#if !defined(BUILD_MSDOS) && !defined(FRAMED) && !defined(__MSX__) && !defined(__SPECTRUM__)
  ROLE(R_RULE);
  gotoxy(0,BOTTOM_PANEL_Y-1);
  for(j=0;j<SCREEN_WIDTH/8;j++)
    cputs(PANEL_SPACER);
#endif
  ROLE(R_HINT);

#if defined(__MSX__)
  msx_footer(in_game, lobby.count>0);
#elif defined(__SPECTRUM__)
  zx_footer(in_game, lobby.count>0);
#else
  if (lobby.count>0)
  {
    gotoxy(FOOTER_X,BOTTOM_PANEL_Y);
    if (in_game) {
      cputs("Select table" ACTION_VERB " ");
      revers(1); cputs(BOOT_KEY); revers(0);
      cputs(" to " BOOT_WORD);
    } else {
      cputs("Select game" ACTION_VERB " ");
      revers(1); cputs(BOOT_KEY); revers(0);
      cputs(" to view");
    }
  }

#if BOTTOM_PANEL_ROWS > 2
  if (in_game) {
    gotoxy(FOOTER_X,BOTTOM_PANEL_Y+1);
    revers(1); cputs(BACK_KEY); revers(0);
    cputs(" back to games");
  }
#endif

#ifdef __ATARI5200__
  // The keypad's START, 0 and PAUSE are what event_loop() sees as R, Q and C
  gotoxy(FOOTER_X,screen_height-1);
  revers(1); cputs("START"); revers(0);
  cputs(" refresh  ");
  revers(1); cputs("0"); revers(0);
  cputs(" QA  ");
  revers(1); cputs("PAUSE"); revers(0);
  cputs(" name");
#elif defined(__ATARI7800__)
  // The console switches are what event_loop() sees as R, Q and C
  gotoxy(FOOTER_X,screen_height-1);
  revers(1); cputs("PAUSE"); revers(0);
  cputs(" refresh  ");
  revers(1); cputs("SEL+PAUSE"); revers(0);
  cputs(" QA  ");
  revers(1); cputs("SELECT"); revers(0);
  cputs(" name");
#else
  gotoxy(FOOTER_X,screen_height-1);
  revers(1); cputs("R"); revers(0);
  cputs("efresh list   ");

  gotoxy(SCREEN_WIDTH/2-1,screen_height-1);
  revers(1); cputs("Q"); revers(0);
  cputs("A");

  gotoxy(SCREEN_WIDTH-11-LIST_X-FOOTER_X,screen_height-1);
  revers(1); cputs("C"); revers(0);
  cputs("hange name");
#endif
#endif /* __MSX__, __SPECTRUM__ */
#endif
  ROLE(R_TEXT);
}

void refresh_list(bool clearScreen) {
  int16_t api_read_result;
  uint8_t attempt;

  for(attempt=0;attempt<2;attempt++) {

    lobby.count=0;
    page_size = MAX_PAGE_SIZE - (qa_mode ? 3 : 0);

    ROLE(R_STATUS);
    panel_status(1,in_game ? "Retrieving Tables.." : "Retrieving Games..");

    lobby_url(false);
    strcat(buf, "&pagesize=");
    itoa(page_size, buf+strlen(buf), 10);
    strcat(buf, "&page=");
    itoa(page, buf+strlen(buf), 10);

    network_open(buf, OPEN_MODE_HTTP_GET_H, OPEN_TRANS_NONE);
    api_read_result = network_read(buf, (uint8_t*)&lobby, sizeof(lobby));
    network_close(buf);

    if (clearScreen && (attempt==1 || api_read_result>0)) {
      banner();
      if (qa_mode) {
        ROLE(R_NOTE);
        cputsxy(LIST_X,QA_NOTE_Y,QA_NOTE_1);
        cputsxy(LIST_X,QA_NOTE_2_Y,QA_NOTE_2);
      }
    }

#ifndef TITLE_IN_FRAME
    TITLE_COLOR(1);
    ROLE(R_USER);
    cputsxy(SCREEN_WIDTH-LIST_X-strlen(username),0, username);
    TITLE_COLOR(0);
#endif

    if (api_read_result<0) {
      // Possibly reached end of list and didn't read due to 404, reset page to 0
      if (!attempt)
        page=0;
    } else if (api_read_result < 3 + (in_game ? sizeof(ServerDetails) : sizeof(GameDetails)) || lobby.count == 0 || lobby.count > page_size) {
      lobby.count = 0;
    } else {
      // Up on an empty list leaves selected at -1
      if (selected < 0 || selected >= lobby.count) {
        selected = 0;
      }
      break;
    }

  }

  // Check for more pages if we received a full page size reponse
  more_pages = lobby.count == page_size;
  display_list(-1);

  // Say why the list is empty on its first row: display_list() clears the panel
  if (!lobby.count) {
    gotoxy(LIST_X,LIST_Y);
    if (api_read_result<0) {
      ROLE(R_ERROR);
      cputs("Could not query Lobby: ");
      itoa(api_read_result, buf, 10);
      cputs(buf);
    } else {
      ROLE(R_STATUS);
      cputs(in_game ? "No tables available." : "No games are online.");
    }
    ROLE(R_TEXT);
  }
}



/**
 * @brief Get username and set key
 */
void get_username() {

#ifdef __MSX__
  // On CONFIG's logo screen rather than over the card
  msx_splash(NULL);
  ROLE(R_TEXT);
  cputsxy(7,19,"What is your name?");
  cputsxy(10,21,"[         ]");
  while (1) {
    inputField(11,21,8,username);
    if (strlen(username)>=2 && strlen(username)<=8)
      break;
  }
  msx_splash("Loading...");  // what the prompt covered, while the list loads
#else
  ROLE(R_NOTE);
  cputsxy(LIST_X,8,"Enter your username:");
#ifdef R_FIELD
  // CONFIG's field: white on blue
  ROLE(R_FIELD);
  cputsxy(LIST_X,10,"           ");
#else
  ROLE(R_TEXT);
  cputsxy(LIST_X,10,"[         ]");
#endif

  while (1) {
    inputField(LIST_X+1,10,8,username);
    if (strlen(username)>=2 && strlen(username)<=8)
      break;
  }
#endif

  write_appkey(CREATOR_ID,APP_ID,KEY_ID,strlen(username), username);  
}


/**
 * @brief Set user name, either from appkey or via input
 */
void register_user(void) {  
  read_appkey(CREATOR_ID,APP_ID,KEY_ID,username);
  
#ifdef __MSX__
  // The welcome is on the main screen; the prompt took over the loading one
  if (strlen(username)==0)
    get_username();
#else
  if (strlen(username)==0)
    get_username();

  ROLE(R_HEAD);
  cputsxy(LIST_X,2,"Welcome, ");
  ROLE(R_COUNT);
  cputs(username);
  ROLE(R_HEAD);
  cputs(".");
  ROLE(R_TEXT);
#endif
}



/**
 * @brief Get the selected server's urls, then mount its client and reboot
*/
void mount() {
  static char *client_path, *host, *filename; 
  static uint8_t i, slot;
  static int16_t api_read_result;

  // Sanity check - a valid server index was selected, and the game type is > 0
  if (lobby.count==0 || selected >= lobby.count || game_type == 0) {
    return;
  } 

  ROLE(R_STATUS);
  panel_status(1,"Retrieving Server..");

  lobby_url(true);
  network_open(buf, OPEN_MODE_HTTP_GET_H, OPEN_TRANS_NONE);
  api_read_result = network_read(buf, (uint8_t*)&INSTANCE, sizeof(InstanceDetails));
  network_close(buf);

  if (api_read_result < 0 || api_read_result < sizeof(InstanceDetails)) {
    ROLE(R_ERROR);
    panel_status(0,"ERROR: Could not get server: ");
    itoa(api_read_result, buf, 10);
    panel_append(buf);
    pause();
    refresh_list(false);
    return;
  }
  
  // Remove the protocol for now, assume TNFS://
  if (client_path = strstr(INSTANCE.client_url, "://"))
    client_path+=3;
  else
    client_path = INSTANCE.client_url;

  strcpy(buf,client_path);
  if (strlen(client_path)>ELLIPSIS_WIDTH) {
    buf[ELLIPSIS_WIDTH/2-1]=buf[ELLIPSIS_WIDTH/2]='.';
    strcpy(buf+ELLIPSIS_WIDTH/2+1,client_path+strlen(client_path)-ELLIPSIS_WIDTH/2+1);
  }
#ifdef _CMOC_VERSION_
  // reboot() prints this once it has left graphics mode
  for (i = 0; i < sizeof(loading_name) - 1 && game_name[i]; i++) {
    char c = game_name[i];
    loading_name[i] = (c >= 'a' && c <= 'z') ? c - 32 : c;
  }
  loading_name[i] = 0;
#endif

  panel_status(0, MOUNTING);
  panel_line(1, buf);

  // Get the host and filename
  if (filename = strstr(client_path,"/")) {
    filename+=1;
  }

  // Get the host
  host = strtok(client_path,"/");

  if (filename == NULL || host == NULL) {
    ROLE(R_ERROR);
    panel_status(0,"ERROR: Invalid client file");
    pause();
    refresh_list(false);
    return;
  }

  // Read current list of hosts from FujiNet
  fuji_get_host_slots((unsigned char*) host_slots, FUJI_HOST_SLOT_COUNT);
  
  // Pick the host slot to use. Default to the last, but choose an existing slot
  // if it already has the same host
  slot = FUJI_HOST_SLOT_COUNT;
  for(i=0;i<FUJI_HOST_SLOT_COUNT;i++) {
    if (stricmp(host, (char*)host_slots[i]) == 0) {
      slot = i;
      break;
    }
  }

  // Update the bottom host slot if needed
  if (slot == FUJI_HOST_SLOT_COUNT) {
    slot=FUJI_HOST_SLOT_COUNT-1;
    strcpy((char*)host_slots[slot], host);
    fuji_put_host_slots((unsigned char*) host_slots, FUJI_HOST_SLOT_COUNT);
  }
  

#ifdef APPKEY_BEFORE_MOUNT
  write_appkey(CREATOR_ID,APP_ID,game_type, strlen(INSTANCE.url), INSTANCE.url);
#endif

  // Mount the file to the device/host slot
  fuji_mount_host_slot(slot);

  // Mount the file to the boot device slot. Read the slots first: the firmware
  // keeps each slot's filename on a write, so sending zeroed entries would
  // repoint the other slots' files to host slot 0 instead of emptying them.
  fuji_get_device_slots(device_slots, FUJI_DEVICE_SLOT_COUNT);
  device_slots[BOOT_DEVICE_SLOT].hostSlot = slot;
  device_slots[BOOT_DEVICE_SLOT].mode = 0;
  strcpy((char*)device_slots[BOOT_DEVICE_SLOT].file, filename);
  fuji_put_device_slots(device_slots, FUJI_DEVICE_SLOT_COUNT);
  fuji_set_device_filename(0, slot, BOOT_DEVICE_SLOT, filename);
  fuji_mount_disk_image(BOOT_DEVICE_SLOT, 1);

#ifndef APPKEY_BEFORE_MOUNT
  // Set the server url in this game type's app key:
  write_appkey(CREATOR_ID,APP_ID,game_type, strlen(INSTANCE.url), INSTANCE.url);  
#endif
  
  // Reboot / run the game
  reboot();
#ifdef REBOOT_MAY_RETURN
  // It said why not
  pause();
  refresh_list(false);
#endif

}

/**
 * @brief Open the selected game's list of servers
 */
void open_game() {
  if (lobby.count==0 || selected >= lobby.count || GAMES[selected].game_type == 0)
    return;

  game_type = GAMES[selected].game_type;
  strcpy(game_name, GAMES[selected].game);
  game_page = page;
  game_selected = selected;

  in_game = true;
  page = 0;
  selected = 0;
  refresh_list(true);
}

/**
 * @brief Return from a game's servers to the games list
 */
void close_game() {
  in_game = false;
  page = game_page;
  selected = game_selected;
  refresh_list(true);
}

void change_selection(int8_t delta) {
    int8_t old_selected = selected;

    selected += delta;

    if (selected <0) {
      selected=0;

      if (page>0) {
        // Go back a page
        page--;
        refresh_list(true);
        return;
      }  else if (!more_pages) {
        selected=lobby.count-1;
      }
    }
    else if (selected >= lobby.count) {
      selected=0;
      
      if (more_pages) {
        // Move to next page
        page++;
        refresh_list(true);
        return;
      } else if (page>0) {
        // Last page, go back to page 0
        page=0;
        refresh_list(true);
        return;
      } 
    }

   
  // Not switching pages, just update the selection
  display_list(old_selected);
        
    
}

/**
 * @brief Open the selected game, or join the selected server
 */
void select_item() {
  if (in_game)
    mount();
  else
    open_game();
}
 
void event_loop() {
  while (true) { 
    readCommonInput();
#ifdef __MSX__
    msx_menu_key();  // the menu's letters onto the keys below
#endif

#ifdef __ADAM__
    // SmartKeys IV-VI do what display_list() labels them
    if (input.key == KEY_SMART_IV)
      input.key = 'r';
    else if (input.key == KEY_SMART_V)
      input.key = 'q';
    else if (input.key == KEY_SMART_VI)
      input.trigger = true;
#endif

    switch (input.key) {
#ifdef _CMOC_VERSION_
      case 's':
      case 'S':
        cycle_colorset();
        banner();
        display_list(-1);
        break;
#endif
      case 'c':
      case 'C':
#ifndef __MSX__
        banner();
#endif
        get_username();
        refresh_list(true);
        break;
      case 'q':
      case 'Q':
        qa_mode = !qa_mode;
        in_game = false;
        page = 0;
        selected = 0;
        refresh_list(true);
        break;
      case 'r':
      case 'R':
        refresh_list(false);
        break;
    case CH_ESC: // Escape / Break - back to games, or quit to config
        if (in_game) {
          close_game();
          break;
        }
#ifdef __MSX__
        if (!msx_confirm("Exit games lobby? Y/N")) {
          msx_status(in_game, lobby.count>0);
          break;
        }
#endif
#ifndef NO_CONFIG_BOOT
        fuji_set_boot_mode(0);
#endif
        COLD_BOOT;
    }
    
    waitvsync();
    // Up/down arrows select the game or server, left goes back to games
    if (input.dirY) {
      change_selection(input.dirY);
    } else if (input.dirX<0 && in_game) {
      close_game();
    }
    
    
    // ifdef hack for Atari, for now
    #ifdef __ATARI__
    // Pressing Option selects the game or server
    if (CONSOL_OPTION(GTIA_READ.consol))
    {
      select_item();
        // Wait until OPTION is released
      while (CONSOL_OPTION(GTIA_READ.consol));
    }
    #endif  

    // Select if return/enter is pressed
    if (input.trigger) {
      select_item();
    }        
  }
}

void main(void)
{
  uint8_t i;

  initialize();
  
  screensize(&i, &screen_height);

  #ifdef BACKGROUND_COLOR
  bordercolor(BACKGROUND_COLOR);
  bgcolor(BACKGROUND_COLOR);
  #endif

  #ifdef FOREGROUND_COLOR
  textcolor(FOREGROUND_COLOR);
  #endif

#ifdef __MSX__
  msx_splash("Loading...");
#else
  banner();
#endif
  
  register_user();
#ifdef FRAMED
  /* redraw the border in place so the username appears without clearing */
  draw_frame(qa_mode ? "## QA MODE ##" : "#FUJINET GAME LOBBY", username, BOTTOM_PANEL_Y-1);
#endif
#ifndef __MSX__
  for(i=0;i<45;i++) waitvsync();
#endif

  refresh_list(true);
  event_loop();
}
