/* Practice library. VERSION is set when it is built. */
int ledger_version(void) { return VERSION; }
#if VERSION >= 2
int ledger_balance(void) { return 1204; }
#endif
