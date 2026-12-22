// Reads a USB Xbox One / Series pad directly from macOS's HID layer and forwards every input
// report to the game over localhost UDP. scripts/xbox_pad.gd starts it, decodes the reports and
// explains why it exists. It never seizes the pad, so other programs keep seeing it.
//
//   xbox_pad <udp port>                    normal use; exits when the game that started it exits
//   xbox_pad <udp port> --replay <file>    test use: sends hex reports from a file, 8 ms apart
//
// Packet: 1 byte connected (0/1), then the raw 19-byte input report (absent when 0).
// Rebuild with ./build.sh in this folder.
#include <IOKit/hid/IOHIDManager.h>
#include <arpa/inet.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

#define REPORT_ID 0x20
#define REPORT_LEN 19

static int sock;
static struct sockaddr_in dest;
static pid_t parent;
static uint8_t last[1 + REPORT_LEN];   // the last packet sent, repeated as a heartbeat

static void send_last(void) {
	size_t n = last[0] ? sizeof last : 1;
	sendto(sock, last, n, 0, (struct sockaddr *)&dest, sizeof dest);
}

static void on_report(void *ctx, IOReturn res, void *sender, IOHIDReportType type, uint32_t id,
		uint8_t *report, CFIndex len) {
	if (id != REPORT_ID || len < REPORT_LEN) return;
	last[0] = 1;
	memcpy(last + 1, report, REPORT_LEN);
	send_last();
}

static void on_removed(void *ctx, IOReturn res, void *sender, IOHIDDeviceRef dev) {
	last[0] = 0;   // the game releases everything, so a pulled cable cannot leave the throttle open
	send_last();
}

static void on_timer(CFRunLoopTimerRef t, void *info) {
	if (getppid() != parent) exit(0);
	send_last();
}

static int replay(const char *path) {
	FILE *f = fopen(path, "r");
	char line[128];
	if (!f) return 1;
	while (fgets(line, sizeof line, f)) {
		last[0] = 1;
		for (int i = 0; i < REPORT_LEN; i++) {
			unsigned v = 0;
			sscanf(line + 2 * i, "%2x", &v);
			last[1 + i] = (uint8_t)v;
		}
		send_last();
		usleep(8000);
	}
	fclose(f);
	return 0;
}

int main(int argc, char **argv) {
	if (argc < 2) return 1;
	parent = getppid();
	sock = socket(AF_INET, SOCK_DGRAM, 0);
	dest.sin_family = AF_INET;
	dest.sin_port = htons((uint16_t)atoi(argv[1]));
	dest.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
	if (argc == 4 && !strcmp(argv[2], "--replay")) return replay(argv[3]);

	IOHIDManagerRef m = IOHIDManagerCreate(kCFAllocatorDefault, kIOHIDOptionsTypeNone);
	int vendor = 0x045e, page = 1, usage = 5;   // Microsoft, Generic Desktop / Game Pad
	const void *keys[] = {CFSTR(kIOHIDVendorIDKey), CFSTR(kIOHIDPrimaryUsagePageKey),
			CFSTR(kIOHIDPrimaryUsageKey), CFSTR(kIOHIDTransportKey)};
	const void *vals[] = {CFNumberCreate(NULL, kCFNumberIntType, &vendor),
			CFNumberCreate(NULL, kCFNumberIntType, &page),
			CFNumberCreate(NULL, kCFNumberIntType, &usage), CFSTR("USB")};
	IOHIDManagerSetDeviceMatching(m, CFDictionaryCreate(NULL, keys, vals, 4,
			&kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks));
	IOHIDManagerRegisterInputReportCallback(m, on_report, NULL);
	IOHIDManagerRegisterDeviceRemovalCallback(m, on_removed, NULL);
	IOHIDManagerScheduleWithRunLoop(m, CFRunLoopGetMain(), kCFRunLoopDefaultMode);
	IOHIDManagerOpen(m, kIOHIDOptionsTypeNone);
	CFRunLoopAddTimer(CFRunLoopGetMain(), CFRunLoopTimerCreate(NULL,
			CFAbsoluteTimeGetCurrent() + 0.25, 0.25, 0, 0, on_timer, NULL), kCFRunLoopDefaultMode);
	CFRunLoopRun();
	return 0;
}
