/* Practice program: stops without saying why, when something it needs is missing */
#include <stdio.h>
#include <string.h>
#include <time.h>

int main(void) {
    char line[256], warehouse[64] = "";
    FILE *config = fopen("/etc/stock-sync/main.conf", "r");
    if (!config) { fputs("stock-sync: stopped\n", stderr); return 1; }
    while (fgets(line, sizeof line, config)) sscanf(line, "warehouse=%63s", warehouse);
    fclose(config);
    if (!*warehouse) { fputs("stock-sync: stopped\n", stderr); return 1; }
    FILE *result = fopen("/var/lib/stock-sync/spool/last-run", "w");
    if (!result) { fputs("stock-sync: stopped\n", stderr); return 1; }
    fprintf(result, "warehouse=%s time=%ld\n", warehouse, (long) time(NULL));
    fclose(result);
    printf("stock-sync: %s is up to date\n", warehouse);
    return 0;
}
