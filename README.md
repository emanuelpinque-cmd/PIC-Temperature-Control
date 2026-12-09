# Temperature control with a PIC16F887

A thermostat written entirely in **PIC assembly**. It measures the temperature with an LM35, compares it with a setpoint typed on a keypad, controls a cooling fan and reports the temperature to a PC.

Final project for **Digital Electronics 2** (Computer Engineering, FCEFyN, Universidad Nacional de Córdoba), November 2025.

| | |
|---|---|
| **Microcontroller** | PIC16F887 at 4 MHz |
| **Language** | Assembly (MPASM) |
| **Peripherals used** | ADC, Timer0, UART, GPIO |
| **External hardware** | LM35 sensor, 4x4 matrix keypad, three 7-segment displays, cooling fan driven by a transistor |

## How it works

The system has two modes. The **D** key switches between them.

| Mode | Displays show | What happens |
|---|---|---|
| **Setpoint** (at power-up) | The desired temperature, 40 by default | Each digit typed enters on the right and shifts the others left |
| **Reading** | The measured temperature | The sensor is sampled about every 150 ms |

In both modes the program compares the last measured temperature with the setpoint:

| Condition | RD7 (fan transistor) |
|---|---|
| Temperature < setpoint | 1 |
| Temperature ≥ setpoint | 0 |

## Program structure

Almost everything happens inside the interrupt routine, driven by Timer0. The main loop only sends data to the PC.

```mermaid
flowchart TD
    T["Timer0 interrupt, every ~10 ms"] --> A["DEC_TO_BIN<br/>setpoint digits to binary"]
    A --> B["T0IF_ISR<br/>refresh one display, count down the debounce"]
    B --> C["RBIF_ISR<br/>scan the keypad if the debounce time is over"]
    C --> D["readTemp<br/>sample the LM35, convert to digits"]
    D --> E{"Temperature ≥ setpoint?"}
    E -- Yes --> F["RD7 = 0"]
    E -- No --> G["RD7 = 1"]
    F --> H["Reload Timer0 and return"]
    G --> H
```

### Timer0

With a 1:256 prescaler and a preload of 217, at 1 µs per instruction cycle:

```
(256 - 217) · 256 · 1 µs ≈ 10 ms
```

### Displays

The three displays share the segment lines on PORTD. PORTE turns on one display per interrupt, so a full refresh takes three interrupts, about 30 ms. A lookup table turns each digit into its segments.

### Keypad

The program drives one line of RB0–RB3 low at a time and reads RB4–RB7, which use the internal pull-ups. It scans from the timer interrupt instead of using the PORTB change interrupt. After each scan in setpoint mode it waits 25 ticks, about 250 ms, so one press isn't read several times.

### Temperature measurement

The ADC result is left-justified and only the upper 8 bits are used. With a 5 V reference:

```
5 V / 256         = 19.53 mV per step
19.53 mV / 10 mV  = 1.95 °C per step     (the LM35 gives 10 mV/°C)
```

The program multiplies the reading by 2 to get degrees. This is a cheap approximation of 1.95: a single addition, with an error of about 2.4 %.

### Number conversion

The PIC16 has no multiply or divide instructions:

- **Digits to binary** (`DEC_TO_BIN`): multiplies by 10 with additions, as `10x = 8x + 2x`.
- **Binary to digits** (`BIN2DEC`): subtracts 100 and then 10 repeatedly, counting how many times each one fits.

### Serial output

The UART runs at **19200 baud, 8N1** (`SPBRG = 12`, `BRGH = 1`) and sends lines like this one:

```
Temperatura 026
```

## Pinout

| Pins | Direction | Use |
|---|---|---|
| RA0 / AN0 | Input | LM35 output |
| RB0–RB3 | Output | Keypad scan lines |
| RB4–RB7 | Input | Keypad read lines, with internal pull-ups |
| RC6 / TX | Output | Serial data to the PC |
| RC7 / RX | Input | Configured, not used |
| RD0–RD6 | Output | Display segments a–g |
| RD7 | Output | Cooling fan, through a transistor |
| RE0–RE2 | Output | Display selection |

## Build

The code uses MPASM syntax. It was developed in MPLAB X with **MPASM 5.87**; newer MPLAB X versions (6.0 onwards) no longer include that assembler.

1. Create a project for the PIC16F887 with the MPASM toolchain.
2. Add [`src/main.asm`](src/main.asm) as the only source file.
3. Set the configuration bits in MPLAB X, since the source doesn't define them. The timings assume a 4 MHz clock.
4. Build and program the device.

## Known limitations

- **The sensor is only sampled in reading mode.** While the setpoint is being edited, the control uses the last measurement.
- **Resolution is about 2 °C**, because only 8 bits of the ADC are used.
- **There is no hysteresis**, so the output can switch back and forth near the setpoint.
- **The interrupt routine doesn't save W and STATUS**, so an interrupt in the middle of a transmission can corrupt a character.
- **Only the digits and D are meant to be pressed.** The other keys are not filtered out in setpoint mode.
- **The serial delay is longer than its name.** `Delay_1s` takes about 2.5 s, because the inner counters restart from 256 after the first pass.
- **The display tables end exactly at address 0x00FF.** They are read by adding to `PCL` without setting `PCLATH`, so adding even one instruction before them would break the last digits.

## Possible improvements

- Average several readings to steady the displayed value
- Use the full 10 bits of the ADC
- Add hysteresis around the setpoint
- Save and restore the context in the interrupt routine

## License

Released under the [MIT License](LICENSE).
