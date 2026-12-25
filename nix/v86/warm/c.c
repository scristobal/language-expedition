#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

int main(void) {
    char *name = malloc(20);
    strcpy(name, "bread");
    printf("%s %.2f %zu\n", name, sqrt(2), strlen(name));
    free(name);
}
