// Experiment 7 Task: a reaction-time game.
//   SW1 starts a round: the LED goes off, and after a random 1 to 3 s it turns green.
//   SW2 as soon as it's green: your reaction time in ms. SW2 before green: a false start (red).
// Provided: the pins, the 1 ms clock, the debouncing of both buttons, and show().
// Write the five TODOs (highlighted).
#include "TM4C123.h"

// Clocks
#define RCGC_GPIOF (1U << 5) // RCGCGPIO bit for Port F
#define RCGC_TIMER1 (1U << 1) // RCGCTIMER bit for Timer1

// Port F pins
#define SW2 (1U << 0) // PF0: react (locked at reset)
#define RED_LED (1U << 1) // PF1
#define BLUE_LED (1U << 2) // PF2
#define GREEN_LED (1U << 3) // PF3
#define SW1 (1U << 4) // PF4: start a round
#define LEDS (RED_LED | BLUE_LED | GREEN_LED)
#define SWITCHES (SW1 | SW2)

#define GPIO_UNLOCK 0x4C4F434B // "LOCK" in ASCII: written to GPIOF->LOCK to unlock CR

// Timer1 register values
#define CFG_32BIT 0x0 // CFG: one 32-bit timer
#define TAMR_ONESHOT 0x1 // TAMR: one-shot: count down once, then stop
#define CTL_TAEN (1U << 0) // CTL: Timer A enable
#define TATO (1U << 0) // IMR, MIS, ICR: Timer A time-out

#define DEBOUNCE_MS 50 // Quiet time before an edge counts as a new press

typedef enum {
    IDLE, // waiting for SW1 to start a round
    WAITING, // timer running, LED off
    GO // green on, waiting for SW2
    // TODO 1: add the states WAITING (timer running, LED off) and GO (green on)
} State;

volatile State state = IDLE;
volatile uint32_t ms; // Milliseconds since reset, from SysTick
volatile uint32_t go_ms; // ms when the LED turned green
volatile uint32_t reaction; // The last reaction time, in ms (Watch window)
volatile uint32_t best; // The best reaction time so far (0 = no round yet)
volatile uint32_t false_starts; // How many times SW2 came too early

void on_press(uint32_t button);

// ---------------------------------------------------------------- provided: don't change
// Light exactly the LEDs in `led` (0 for off), turning the others off
void show(uint32_t led)
{
    GPIOF->DATA = (GPIOF->DATA & ~LEDS) | led;
}

// Every 1 ms
void SysTick_Handler(void)
{
    ms++;
}

// Every edge of SW1 or SW2, both directions. The quiet-time rule from the Activity, for each
// button: a falling edge after DEBOUNCE_MS of quiet is a press, and calls on_press() once.
volatile uint32_t last_edge[2]; // [0] for SW1, [1] for SW2

void GPIOF_Handler(void)
{
    uint32_t mis = GPIOF->MIS;
    GPIOF->ICR = mis; // Clear the flags of the buttons that interrupted

    for (uint32_t i = 0; i < 2; i++) {
        uint32_t button = (i == 0) ? SW1 : SW2;
        if (mis & button) {
            if (ms - last_edge[i] >= DEBOUNCE_MS && (GPIOF->DATA & button) == 0)
                on_press(button); // A real press of this button
            last_edge[i] = ms; // Every edge restarts its quiet time
        }
    }
}
// ---------------------------------------------------------------- end of provided part

// A debounced press of `button` (SW1 or SW2). What it does depends on the state.
void on_press(uint32_t button)
{
    switch (state) {
    case IDLE:
        if (button == SW1) {
            show(0);
            TIMER1->TAILR = (SystemCoreClock / 1000) * (1000 + (ms % 2000)) - 1;
            TIMER1->CTL |= CTL_TAEN;
            state = WAITING;
        }
        break;
    case WAITING:
        if (button == SW2) {
            // false start: stop the timer, show red, count it, back to IDLE
            TIMER1->CTL &= ~CTL_TAEN;
            show(RED_LED);
            false_starts++;
            state = IDLE;
        }
        break;
    case GO:
        if (button == SW2) {
            // store the reaction, update best if it's the first round or a better time,
            // LED off, back to IDLE
            reaction = ms - go_ms;
            if (best == 0 || reaction < best)
                best = reaction;
            show(BLUE_LED);
            state = IDLE;
        }
        break;
    }
}

// TODO 4: when Timer1A runs out: clear its time-out flag, light green,
//         note the time in go_ms, and go to GO
void TIMER1A_Handler(void)
{

    TIMER1->ICR = TATO; // Clear the time-out flag
    show(GREEN_LED); // Light green
    go_ms = ms; // Note the time
    state = GO; // Go to GO state
}

int main(void)
{
    // Provided: clocks, pins, both buttons' interrupts, the 1 ms clock
    SYSCTL->RCGCGPIO |= RCGC_GPIOF;
    SYSCTL->RCGCTIMER |= RCGC_TIMER1;
    while ((SYSCTL->PRGPIO & RCGC_GPIOF) == 0)
        ;
    while ((SYSCTL->PRTIMER & RCGC_TIMER1) == 0)
        ;

    GPIOF->LOCK = GPIO_UNLOCK; // Unlock PF0 for SW2
    GPIOF->CR |= SW2;
    GPIOF->LOCK = 0;

    GPIOF->DIR = (GPIOF->DIR | LEDS) & ~SWITCHES; // LEDs out, switches in
    GPIOF->PUR |= SWITCHES; // Pull-ups: pressed reads 0
    GPIOF->DEN |= LEDS | SWITCHES;
    GPIOF->IS &= ~SWITCHES; // Both buttons: edge interrupts...
    GPIOF->IBE |= SWITCHES; // ...on both edges, for the quiet-time rule
    GPIOF->ICR = SWITCHES;
    GPIOF->IM |= SWITCHES;
    NVIC_EnableIRQ(GPIOF_IRQn);

    SysTick_Config(SystemCoreClock / 1000); // 1 ms clock

    // TODO 5: set up Timer1A: stopped, 32-bit, one-shot, time-out interrupt enabled in the
    //         timer (IMR) and the NVIC. Don't start it: SW1 does that, once per round.
    TIMER1->CTL &= ~CTL_TAEN; // Stop the timer
    TIMER1->CFG = CFG_32BIT; // 32-bit timer
    TIMER1->TAMR = TAMR_ONESHOT; // One-shot mode
    TIMER1->IMR |= TATO; // Enable time-out interrupt
    NVIC_EnableIRQ(TIMER1A_IRQn); // Enable Timer1A interrupt in NV

    show(0);

    while (1) // Everything happens in the interrupts
    { }
}