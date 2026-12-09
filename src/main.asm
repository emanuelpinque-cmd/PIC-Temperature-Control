LIST P=16F887
#include <p16f887.inc>
; DEFINICIÓN DE VARIABLES (Mapeo de memoria RAM)
D1 equ 0x20 ; dígito de unidades (Display)
D2 equ 0x21 ; dígito de decenas
D3 equ 0x22 ; dígito de centenas
D1TEMP equ 0x24 ; variable temporal para guardar D1
D2TEMP equ 0x25 ; variable temp. para guardar D2
D3TEMP equ 0x26 ; variable temp. para guardar D3
values equ 0x27 ; almacena el valor de la tecla presionada (0-15)
debounce equ 0x28 ; contador (para el antirrebote del teclado)
readding equ 0x29 ; bandera de modo: 0 = Setpoint o 1 = Lectura
;Temperatura
P1 equ 0x30 ; dígito de unidades de la temperatura actual
P2 equ 0x31 ; dígito de decenas de la temperatura actual
P3 equ 0x32 ; dígito de centenas de la temperatura actual
T equ 0x34 ; variable temporal para conversiones
temperatura equ 0x35 ;almacena el valor del ADC (8 bits)
RESULT equ 0x36 ; almacena el Setpoint convertido a binario
TEMP equ 0x37 ; variable temporal
; variables temporales para la conversión BCD a Binario ->
;(DEC_TO_BIN)
TMP_A equ 0x38
TMP_B equ 0x39
TMP_C equ 0x40
TMP_OUT equ 0x41
temperaturaC equ 0x42 ; almacena la temperatura corregida (x2)
;para grados
; variables para la subrutina de retardo
delay1 equ 0x43
delay2 equ 0x44
delay3 equ 0x45
org 0x00 ; al encender
goto inicio ; salta al inicio
org 0x04 ; para Interrupción
goto ISR ; salta a la ISR
ISR:
movf D1,W ; carga D1 en W
movwf D1TEMP ; guarda en D1TEMP
movf D2,W ; igual
movwf D2TEMP
movf D3,W ; igual
movwf D3TEMP
call DEC_TO_BIN ; para conviertir los dígitos BCD (D1-D3) a
;binario (RESULT)
btfsc INTCON, T0IF ; interrupción por Timer0?
call T0IF_ISR ; si -> llama a la rutina del Timer
call RBIF_ISR ; llama a la rutina del teclado
call readTemp ; llama a la lógica de control de temperatura
; conversión ADC a grados
;btfsc readTemp,0
movf temperatura,W ; carga el valor del ADC
addwf temperatura,0 ; lo suma consigo mismo para multip por 2
movwf temperaturaC ; guarda el resultado en temperaturaC
clrf PORTB ; limpia el puerto B
movlw .217 ; carga el valor de precarga del Timer0
movwf TMR0 ; se reinicia el Timer0
retfie ; retorna de la interrupción y habilita interrupciones
;control de Temperatura
readTemp:
call readAdc ; lee el sensor LM35
call BIN2DEC ; convierte el valor binario a decimal osea
;para display
movf RESULT,W ; carga el Setpoint en W
subwf temperaturaC,0 ; Temperatura Actual - Setpoint
btfsc STATUS,C ; chequea Carry si C=1 Temp >= Setpoint
bcf PORTD,RD7 ; si es mayor APAGA el pin RD7 logica invertida
btfss STATUS,C ; si C=0 Temp < Setpoint
bsf PORTD,RD7 ; si es menor ENCIENDE el pin RD7
;Calefactor/Cooler
return
; escaneo del Teclado
; pone un 0 en una columna y leen las filas
CHEK_F1: ; verifica columna 1
bcf PORTB,RB0 ; pone RB0 a 0
btfss PORTB,RB4 ; fila 1 seria RB4 en 0?
retlw 0x01 ; si, retorna tecla 1
btfss PORTB,RB5 ; fila 2 seria RB5 en 0?
retlw 0x02 ;si, retorna tecla 2
btfss PORTB,RB6 ; fila 3 RB6 en 0?
retlw 0x03 ; si, retorna tecla 3
btfss PORTB,RB7 ; fila 4 RB7 en 0?
retlw 0x0A ; si, retorna tecla A
return
CHEK_F2:
bcf PORTB, RB1
btfss PORTB, RB4
retlw 0x04
btfss PORTB, RB5
retlw 0x05
btfss PORTB,RB6
retlw 0x06
btfss PORTB,RB7
retlw 0x0B
return
CHEK_F3:
bcf PORTB, RB2
btfss PORTB, RB4
retlw 0x07
btfss PORTB, RB5
retlw 0x08
btfss PORTB,RB6
retlw 0x09
btfss PORTB,RB7
retlw 0x0C
return
CHEK_F4:
bcf PORTB, RB3
btfss PORTB, RB4
retlw 0x0D
btfss PORTB, RB5
retlw 0x00
btfss PORTB,RB6
retlw 0x0E
btfss PORTB,RB7
retlw 0x0F ; tecla D para cambio de modo
return
; Rutina de interrupción de teclado (RBIF)
RBIF_ISR:
movlw b'00001111'
movwf PORTB ; restauramos puerto B
; antirrebote
movlw .1
subwf debounce,0 ; comparamos debounce con 1
btfss STATUS,Z ;no es 1, tiempo de espera
goto ending ; sale de la rutina
movf PORTB, W ; lee puerto B
bsf PORTD,7
; logica de escaneo
movlw 0x20 ; ning tecla
movwf values
call CHEK_F1 ; llama a escanear Columna 1
bsf PORTB,RB0 ; restaura Columna 1
call CHEK_F2 ; llama a escanear Columna 2
bsf PORTB,RB1
call CHEK_F3 ; llama a escanear Columna 3
bsf PORTB,RB2
call CHEK_F4 ; llama a escanear Columna 4
bsf PORTB,RB3
movwf values ; guarda el resultado del escaneo en values
movlw 0x0F ; tecla de cambio de modo
subwf values,0
btfsc STATUS,Z ; si se presiona D
goto changeStatus ; cambia el modo setpoint o lectura
btfsc readding,0 ; en modo lectura ignora otras teclas
goto ending
; actualizamos el Setpoint
movlw 0x20
subwf values,0 ; verificamos si es una tecla válida
btfss STATUS,Z
call updateValue ; actualiza los dígitos
skip2 movlw .25 ; reinicia el contador de antirrebote
movwf debounce
ending bcf INTCON, RBIF ; limpia la bandera de interrupción
return
; rutina de interrupción del Timer0 T0IF
T0IF_ISR:
btfss readding,0 ; readding=0 Modo Setpoint
call showDisp ; muestra dígitos del setpoint
btfsc readding,0 ;i readding=1 Modo Lectura
call showDisp2 ; muestramos temperatura actual
; decrementa el contador de antirrebote
decfsz debounce,1
goto skip
bsf debounce,0 ; llega a 0 lo deja en 1 para leer
skip bcf INTCON,T0IF ; limpia la bandera del timer
return
; actualiza el registro de los displays
updateValue:
movf values,W
movwf D1 ; nuevo valor pasaD1
movf D1TEMP,W
movwf D2 ; viejo D1 pasa D2
movf D2TEMP,W
movwf D3 ; viejo D2 pasa D3
return
;Multiplexado Setpoint
showDisp:
btfsc PORTE,0 ; display 1 activo
movf D1,W ; carga D1
btfsc PORTE,1
movf D2,W
btfsc PORTE,2
movf D3,W
call tabla ; llama a tabla
movwf PORTD ; muestra en puerto D
rlf PORTE,1 ; rota el bit de control para el siguiente display
movlw .0
subwf PORTE,0
btfsc STATUS,Z ; si rota 0 reinicia
bsf PORTE,0
return
;multiplexado temperatura actual
showDisp2:
btfsc PORTE,0
movf P1,W ; carga unidades
btfsc PORTE,1
movf P2,W ; carga decenas
btfsc PORTE,2
movf P3,W ; carga centenas
call tabla2
movwf PORTD
rlf PORTE,1
movlw .0
subwf PORTE,0
btfsc STATUS,Z
bsf PORTE,0
return
inicio:
CLRWDT ; limpiar
CLRF ANSEL ; Digital
CLRF ANSELH
BANKSEL TRISC
BCF TRISC, 4 ; LED Salida
BCF TRISC, 6 ; TX Salida
BSF TRISC, 7 ; RX Entrada
BANKSEL PORTC
BSF PORTC, 6 ; TX en Alto
; CONFIGURAR UART
BANKSEL SPBRG
MOVLW d'12' ; 12 = 19200
MOVWF SPBRG
MOVLW b'00100100' ; TXEN=1, BRGH=1
MOVWF TXSTA
BANKSEL RCSTA
MOVLW b'10010000' ; SPEN=1, CREN=1
MOVWF RCSTA
BANKSEL PORTC
movlw .9
movwf D1
; Pausa para estabilizar
;CALL Delay_1s
banksel ADCON1
movwf b'00000000' ; justificación izquierda
movwf ADCON1
banksel TRISA
BSF TRISA,0 ; RA0 como entrada
banksel ANSEL
bsf ANSEL,0
banksel ADCON0
movlw b'11000000'
movwf ADCON0
banksel OPTION_REG
bsf STATUS,RP0
movlw b'00000111' ; Pull-ups no y prescaler 1:256
movwf OPTION_REG
movlw b'10101000' ; Habilita GIE, T0IE, RBIE
movwf INTCON
bsf STATUS,RP1
clrf ANSEL
clrf ANSELH
movlw b'00010000' ; AN4 = 1, los demás analógicos = 0
movwf ANSEL
bcf STATUS,RP1
movlw b'00000000' ;TRISD Salida (Displays)
movwf TRISD
movlw b'11110000'
movwf TRISE
movlw b'11110000'; TRISB: RB4-7 Entradas - RB0-3 Salidas
movwf TRISB
movlw b'00000000'
movwf IOCB
bcf STATUS,RP0
clrf PORTD
clrf PORTA
clrf PORTB
;movlw b'00000000'
;movwf PORTB
bsf PORTE,RE0 ; inicia multiplexado en primer display
clrf D1
clrf D2
clrf D3
;clrf D4
clrf P1
clrf P2
clrf P3
clrf readding
clrf temperaturaC
movlw .0
movwf D1
movwf D2
movwf D3
;movwf D4
bsf debounce,0 ;antirrebote
movlw .217 ; precarga TMR0
movwf TMR0
movlw .4
movwf D2
;para mandar datos a pc
bucle:
call Send_Temperatura ; envia la temperatura por puerto serie
call Delay_1s ; espera1 segundo
goto bucle
tabla:
addwf PCL,1
retlw b'00111111'
retlw b'00000110'
retlw b'01011011'
retlw b'01001111'
retlw b'01100110'
retlw b'01101101'
retlw b'01111101'
retlw b'00000111'
retlw b'01111111'
retlw b'01101111'
tabla2:
addwf PCL,1
retlw b'00111111'
retlw b'00000110'
retlw b'01011011'
retlw b'01001111'
retlw b'01100110'
retlw b'01101101'
retlw b'01111101'
retlw b'00000111'
retlw b'01111111'
retlw b'01101111'
changeStatus: ;subrutina para cambiar modo
comf readding
goto skip2
; CONVERSIÓN BINARIO A DECIMAL
; separa temperaturaC en centenas P3 decenas P2 unidades P1
BIN2DEC:
movf temperaturaC, W ;carga valor corregido
movwf T ; copiamos el valor a temporal
clrf P1
clrf P2
clrf P3
CONVERT_LOOP:
; Chequea Centenas
; ¿T >= 100 ? ? centenas
movlw .100
subwf T, W
btfsc STATUS, C ; Si T >= 100
goto ES_CENTENA
; Chequea Decenas
; ¿T >= 10 ? ? decenas
movlw .10
subwf T, W
btfsc STATUS, C ; Si T >= 10
goto ES_DECENA
; Si no es >=10 ni >=100 ? unidades
movf T, W
movwf P1
return
ES_CENTENA:
movlw .100
subwf T, F ; Resta 100
incf P3, F ; Incrementa contador centenas
goto CONVERT_LOOP
ES_DECENA:
movlw .10
subwf T, F ; Resta 10
incf P2, F ; Incrementa contador decenas
goto CONVERT_LOOP
; para leer el ADC
readAdc:
movlw .1
subwf debounce,0
btfss STATUS,Z ; lee si debounce == 1
return
bsf ADCON0,ADON ; PRENDE ADC
call delayADC ; espera adquisición
bsf ADCON0,GO ; inicia conversión
btfsc ADCON0,GO ; espera a que termine
goto $-1
banksel ADRESH
movf ADRESH,W ; lee resultado
banksel temperatura
movwf temperatura ; guarda
bcf ADCON0,ADON ; apaga ADC
movlw .15
movwf debounce ; reinicia temporizador de lectura
return
delayADC: ; retardo para el tiempo de adquisición del ADC
nop ; 1 us
nop ; 2 us
nop ; 3 us
nop ; 4 us
nop ; 5 us
nop ; 6 us
nop ; 7 us
nop ; 8 us
nop ; 9 us
nop ; 10 us
nop ; 11 us
nop ; 12 us
nop ; 13 us
nop ; 14 us
nop ; 15 us
nop ; 16 us
nop ; 17 us
nop ; 18 us
nop ; 19 us
nop ; 20 us
nop ; 21 us
nop ; 22 us
nop ; 23 us
nop ; 24 us
nop ; 25 us
nop ; 26 us
nop ; 27 us
nop ; 28 us
nop ; 29 us
nop ; 30 us
nop ; 31 us
nop ; 32 us
nop ; 33 us
nop ; 34 us
nop ; 35 us
nop ; 36 us
nop ; 37 us
nop ; 38 us
nop ; 39 us
nop ; 40 us
return
; CONVERSIÓN DECIMAL A BINARIO para Setpoint
; Convierte D1, D2, D3 (BCD) a un valor binario en RESULT
DEC_TO_BIN:
; RESULT = D1 Unidades
movf D1,W
movwf RESULT
; calcular D2 * 10
; TMP_A = 2*D2
movf D2,W
movwf TMP_A
addwf TMP_A,F ; TMP_A = 2*D2
; TMP_B = 8*D2
movf D2,W
movwf TMP_B
addwf TMP_B,F ; 2*D2
movf TMP_B,W
addwf TMP_B,F ; 4*D2
movf TMP_B,W
addwf TMP_B,F ; 8*D2
; TMP_OUT = 8*D2 + 2*D2 = 10*D2
movf TMP_A,W
addwf TMP_B,F
movf TMP_B,W
movwf TMP_OUT
; RESULT += TMP_OUT
movf TMP_OUT,W
addwf RESULT,F
; calcular D3 * 10
movf D3,W
movwf TMP_A
addwf TMP_A,F ; TMP_A = 2*D3
movf D3,W
movwf TMP_B
addwf TMP_B,F ; 2*D3
movf TMP_B,W
addwf TMP_B,F ; 4*D3
movf TMP_B,W
addwf TMP_B,F ; 8*D3
movf TMP_A,W
addwf TMP_B,F ; TMP_B = 10*D3
movf TMP_B,W
movwf TMP_OUT ; TMP_OUT = 10*D3
; TMP_OUT = D3*10
; calcular (D3*10)*10 = D3*100
; TMP_A = 2*TMP_OUT
movf TMP_OUT,W
movwf TMP_A
addwf TMP_A,F
; TMP_B = 8*TMP_OUT
movf TMP_OUT,W
movwf TMP_B
addwf TMP_B,F
movf TMP_B,W
addwf TMP_B,F
movf TMP_B,W
addwf TMP_B,F
; TMP_C = TMP_B + TMP_A = 10*TMP_OUT = 100*D3
movf TMP_A,W
addwf TMP_B,F
movf TMP_B,W
movwf TMP_C
; RESULT += TMP_C
movf TMP_C,W
addwf RESULT,F
return
; RUTINAS UART
Send_Temperatura:
MOVLW 'T'
CALL Tx
MOVLW 'e'
CALL Tx
MOVLW 'm'
CALL Tx
MOVLW 'p'
CALL Tx
MOVLW 'e'
CALL Tx
MOVLW 'r'
CALL Tx
MOVLW 'a'
CALL Tx
MOVLW 't'
CALL Tx
MOVLW 'u'
CALL Tx
movlw 'r'
CALL Tx
movlw 'a'
CALL Tx
movlw ' '
CALL Tx
movlw 0x30 ; Convierte BCD a ASCII
addwf P3,0; P3 (Centenas) + '0'
CALL Tx
movlw 0x30
addwf P2,0 ; P2 (Decenas) + '0'
CALL Tx
movlw 0x30
addwf P1,0 ; P1 (Unidades) + '0'
CALL Tx
MOVLW 0x0D ; Retorno de carro
CALL Tx
MOVLW 0x0A ; Salto de línea
CALL Tx
RETURN
Tx:
BANKSEL PIR1
BTFSS PIR1, TXIF ; Espera a que el buffer esté vacío
GOTO $-1
BANKSEL TXREG
MOVWF TXREG; Envía el dato en W
BANKSEL PORTC
CLRWDT
RETURN
; DELAY
Delay_1s:
MOVLW d'10'
MOVWF delay3
MOVLW d'100'
MOVWF delay2
MOVLW d'100'
MOVWF delay1
Loop_D:
CLRWDT
DECFSZ delay1, f
GOTO Loop_D
DECFSZ delay2, f
GOTO Loop_D
DECFSZ delay3, f
GOTO Loop_D
RETURN
END
