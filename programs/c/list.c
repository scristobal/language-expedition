#include <stdio.h>

struct item {
    const char *name;
    int price;
};

int main(void) {
    struct item items[] = {{"bread", 3}, {"milk", 2}, {"apples", 4}};
    int count = sizeof items / sizeof items[0];
    int total = 0;

    for (int i = 0; i < count; i++) {
        printf("%s: %d\n", items[i].name, items[i].price);
        total += items[i].price;
    }

    printf("Total: %d\n", total);
}
