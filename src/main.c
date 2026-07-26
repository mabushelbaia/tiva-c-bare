/**
 * @file    main.c
 * @brief   Blink the blue LED (PF2) on EK-TM4C123GXL
 */

#include "TM4C123.h"

#define LED_BLUE (1U << 2)

static void delay(volatile uint32_t count)
{
    while (count--) {
        __NOP();
    }
}

int main(void)
{
    SYSCTL->RCGCGPIO |= (1U << 5);
    while (!(SYSCTL->PRGPIO & (1U << 5))) { }

    GPIOF->DIR |= LED_BLUE;
    GPIOF->DEN |= LED_BLUE;

    while (1) {
        GPIOF->DATA ^= LED_BLUE;
        delay(400000);
    }
}
