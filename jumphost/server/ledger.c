/* Practice program that needs version 2 of libledger */
#include <stdio.h>
int ledger_version(void);
int ledger_balance(void);

int main(void) {
    printf("ledger, library version %d, balance %d\n", ledger_version(), ledger_balance());
    return 0;
}
