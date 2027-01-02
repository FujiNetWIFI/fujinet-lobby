/* netraw.c -- see netraw.h. The transaction shapes mirror intv/fujinet.bas
 * byte-for-byte (STATUS with two zero 8-bit params, READ with one 16-bit
 * length param), as ../nes/netraw.c does. The cartridge gives the network
 * device up to 90 s, and fn_commit() gives up after fn_default_timeout, 15 s,
 * so net_finish() raises that for these transactions.
 */

#include <fujinet-network.h>

#include "fujiraw.h"
#include "netraw.h"
#include "state.h"

#define NET_TIMEOUT 91          /* seconds: outlasts the cartridge's own */

static bool net_finish(void)
{
    unsigned char saved = fn_default_timeout;
    bool acked;

    fn_default_timeout = NET_TIMEOUT;
    acked = fnraw_finish();
    fn_default_timeout = saved;
    return acked;
}

/* Append value as decimal ASCII (no leading zeros) straight into the TX
 * page. */
static void tx_dec(unsigned int value)
{
    unsigned int div = 10000u;
    unsigned char started = 0;
    unsigned char digit;

    for (; div > 1; div /= 10u) {
        digit = (unsigned char)((value / div) % 10u);
        if (digit != 0 || started) {
            fn_tx((unsigned char)('0' + digit));
            started = 1;
        }
    }
    fn_tx((unsigned char)('0' + (unsigned char)(value % 10u)));
}

bool netraw_fault;
unsigned char netraw_err;

/* NDeviceStatus: bytes 0-1 = bytes available (LE), byte 3 = error code,
 * 1 = SUCCESS. An HTTP error response still has a real, readable body, so
 * `avail` alone cannot tell it apart from a good reply; the error byte can.
 * A failure sets netraw_fault/netraw_err (netraw.h). */
static bool netraw_status(unsigned int *avail)
{
    volatile unsigned char *reply;

    *avail = 0;
    fnraw_begin(FUJI_DEVICEID_NETWORK, NETCMD_STATUS);
    fnraw_param8(0, 1);
    fnraw_param8(0, 2);
    if (!net_finish()) {
        netraw_err = FN_ERRCODE != FN_OK ? FN_ERRCODE : FN_REPLYCMD;
        netraw_fault = true;
        return false;
    }
    reply = FN_REPLY;
    *avail = (unsigned int)reply[0] | ((unsigned int)reply[1] << 8);
    if (reply[3] == 1)
        return true;
    netraw_err = reply[3];
    netraw_fault = (bool)(reply[3] != NET_ERR_NOT_FOUND);
    return false;
}

/* Poll until `want` bytes are waiting. Gives up after a second and leaves the
 * read to come back short. */
static void wait_for(unsigned int want)
{
    unsigned int avail;
    unsigned char poll;

    for (poll = 0; poll < 60; poll++) {
        netraw_status(&avail);
        if (avail >= want)
            break;
        wait_frames(1);
    }
}

bool netraw_lobby_open(unsigned char what, unsigned int offset)
{
    unsigned int prev, avail;
    unsigned char poll;

    fnraw_begin(FUJI_DEVICEID_NETWORK, NETCMD_OPEN);
    fnraw_param8(OPEN_MODE_HTTP_GET_H, 1);
    fnraw_param8(OPEN_TRANS_NONE, 2);
    fnraw_tx_str(qa_mode ? QA_URL : LOBBY_URL);
    if (what != NET_GAMES) {
        fn_tx('/');
        tx_dec(game_type);
    }
    if (what == NET_JOIN) {
        fn_tx('/');
        tx_dec(table_id);
    }
    fnraw_tx_str("?bin=1&platform=atari7800");
    if (what != NET_JOIN) {
        fnraw_tx_str("&pagesize=");
        tx_dec(FETCH_ENTRIES);
        fnraw_tx_str("&offset=");
        tx_dec(offset);
    }
    if (!net_finish()) {
        netraw_err = FN_ERRCODE != FN_OK ? FN_ERRCODE : FN_REPLYCMD;
        netraw_fault = true;
        return false;
    }

    /* Settle: poll until the available count is nonzero and holds still
     * across consecutive polls, one vblank apart -- intv's net_open_settled.
     * Falling out of the loop with zero bytes is not a failure here; the
     * first read simply comes back short and the caller shows an empty
     * page. */
    prev = 0;
    for (poll = 0; poll < 20; poll++) {
        wait_frames(1);
        if (!netraw_status(&avail))
            return false;
        if (avail != 0 && avail == prev)
            break;
        prev = avail;
    }
    return true;
}

unsigned int netraw_read(unsigned int want)
{
    wait_for(want);
    fnraw_begin(FUJI_DEVICEID_NETWORK, NETCMD_READ);
    fnraw_param16(want, 1);
    if (!net_finish())
        return 0;
    return (unsigned int)FN_RXLEN_LO | ((unsigned int)FN_RXLEN_HI << 8);
}

void netraw_close(void)
{
    fnraw_begin(FUJI_DEVICEID_NETWORK, NETCMD_CLOSE);
    net_finish();
}
