/*
 * assembly.s
 *
 */
 
 @ DO NOT EDIT
	.syntax unified
    .text
    .global ASM_Main
    .thumb_func
@ DO NOT EDIT
vectors:
	.word 0x20002000
	.word ASM_Main + 1
@ DO NOT EDIT label ASM_Main
ASM_Main:
	@ Add simple startup delay using inline loop (no function call)
	LDR R4, STARTUP_DELAY
startup_delay_loop:
	SUBS R4, R4, #1
	BNE startup_delay_loop

	@ Enable clock for GPIOA and B by setting bit 17 and 18 in RCC_AHBENR
	LDR R0, RCC_BASE
	LDR R1, [R0, #0x14]
	LDR R2, AHBENR_GPIOAB	@ AHBENR_GPIOAB is defined under LITERALS at the end of the code
	ORRS R1, R1, R2
	STR R1, [R0, #0x14]

	@ Small delay after enabling clocks (inline)
	LDR R4, CLOCK_DELAY
clock_delay_loop:
	SUBS R4, R4, #1
	BNE clock_delay_loop

	LDR R0, GPIOA_BASE		@ Enable pull-up resistors for pushbuttons
	MOVS R1, #0b01010101
	STR R1, [R0, #0x0C]
	LDR R1, GPIOB_BASE  	@ Set pins connected to LEDs to outputs
	LDR R2, MODER_OUTPUT
	STR R2, [R1, #0]
	MOVS R2, #0         	@ NOTE: R2 will be dedicated to holding the value on the LEDs

@ TODO: Add code, labels and logic for button checks and LED patterns
main_loop:
	@ Read button states for priority checks (SW2, SW3)
	LDR R0, GPIOA_BASE
	LDR R3, [R0, #0x10]		@ Read GPIOA IDR (input data register)

	@ Check SW2 (bit 2) - Pattern 0xAA
	MOVS R4, #0b100			@ Mask for bit 2
	TST R3, R4				@ Test if SW2 is pressed (bit will be 0 when pressed)
	BNE check_sw3			@ If not pressed, check next button
	MOVS R2, #0xAA			@ Set LED pattern to 0xAA
	B write_leds_direct		@ Write directly without position conversion

check_sw3:
	@ Check SW3 (bit 3) - Freeze pattern
	MOVS R4, #0b1000		@ Mask for bit 3
	TST R3, R4				@ Test if SW3 is pressed
	BNE determine_delay		@ If not pressed, continue normal operation
	B write_leds			@ If pressed, write current pattern with position conversion

determine_delay:
	@ Read button states FRESH right before delay decision
	LDR R0, GPIOA_BASE
	LDR R3, [R0, #0x10]		@ Fresh button reading for SW1

	@ Check SW1 (bit 1) - Short delay (0.3s)
	MOVS R4, #0b10			@ Mask for bit 1
	TST R3, R4				@ Test if SW1 is pressed NOW
	BNE use_long_delay		@ If not pressed, use long delay
	LDR R4, SHORT_DELAY_CNT	@ Use short delay
	B perform_delay

use_long_delay:
	LDR R4, LONG_DELAY_CNT	@ Use long delay (0.7s)

perform_delay:
	@ Perform delay inline (no function call)
	MOVS R5, R4				@ Copy delay count to R5
timing_delay_loop:
	SUBS R5, R5, #1			@ Decrement counter
	BNE timing_delay_loop	@ Continue if not zero

check_increment:
	@ Read button states AGAIN right before increment decision
	LDR R0, GPIOA_BASE
	LDR R3, [R0, #0x10]		@ Fresh button reading for SW0

	@ Check SW0 (bit 0) - Increment by 2
	MOVS R4, #0b1			@ Mask for bit 0
	TST R3, R4				@ Test if SW0 is pressed NOW
	BNE increment_by_1		@ If not pressed, increment by 1
	ADDS R2, R2, #2			@ Increment by 2
	B write_leds

increment_by_1:
	ADDS R2, R2, #1			@ Increment by 1

write_leds:
	@ This is for normal counting - convert count to LED position pattern
	LDR R1, GPIOB_BASE

	@ Convert count to LED position pattern (only one LED on at a time)
	@ Check if count is 0
	CMP R2, #0
	BEQ write_zero			@ If count is 0, turn off all LEDs

	@ Calculate LED position: (count - 1) mod 8
	MOVS R4, R2				@ Copy count
	SUBS R4, R4, #1			@ Subtract 1 (count 1 = LED 0)

	@ Simple modulo 8 using repeated subtraction
mod8_loop:
	CMP R4, #8				@ Compare with 8
	BLT create_pattern		@ If less than 8, we're done
	SUBS R4, R4, #8			@ Subtract 8
	B mod8_loop				@ Continue

create_pattern:
	@ R4 now contains LED position (0-7)
	MOVS R5, #1				@ Start with pattern 00000001
	CMP R4, #0				@ Check if position 0
	BEQ write_pattern		@ If position 0, pattern is ready

shift_pattern:
	LSLS R5, R5, #1			@ Shift left by 1 position
	SUBS R4, R4, #1			@ Decrement position counter
	BNE shift_pattern		@ Continue until position reached
	B write_pattern

write_zero:
	MOVS R5, #0				@ All LEDs off for count 0

write_pattern:
	STR R5, [R1, #0x14]		@ Write LED pattern to GPIOB ODR
	B main_loop

write_leds_direct:
	@ This is for SW2 (0xAA) and SW3 (freeze) - write R2 directly
	LDR R1, GPIOB_BASE
	STR R2, [R1, #0x14]		@ Write R2 directly to GPIOB ODR
	B main_loop

@ LITERALS; DO NOT EDIT
	.align
RCC_BASE: 			.word 0x40021000
AHBENR_GPIOAB: 		.word 0b1100000000000000000
GPIOA_BASE:  		.word 0x48000000
GPIOB_BASE:  		.word 0x48000400
MODER_OUTPUT: 		.word 0x5555
@ TODO: Add your own values for these delays
LONG_DELAY_CNT: 	.word 1400000		@ Approximately 0.7 seconds at 8MHz (adjust for your clock)
SHORT_DELAY_CNT: 	.word 600000		@ Approximately 0.3 seconds at 8MHz (adjust for your clock)
STARTUP_DELAY:		.word 100000		@ Short delay for system startup stability
CLOCK_DELAY:		.word 1000			@ Brief delay after enabling clocks
