#include <stdio.h>

void swap(int *a, int *b) {
    int old = *a;
    *a = *b;
    *b = old;
}

int main(void) {
    int tea = 1, jam = 2;

    printf("tea is %d, jam is %d\n", tea, jam);
    swap(&tea, &jam);
    printf("tea is %d, jam is %d\n", tea, jam);
}
