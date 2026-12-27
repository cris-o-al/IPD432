# IPD432 — Tarea 4: High-Level Synthesis y Coprocesador Vectorial (Nexys4 DDR)

**Autor:** Cristóbal Valenzuela Brintrup (`cristobal.valenzuelb@usm.cl`)  
**Herramientas:** Vitis HLS 2025.2 y Vivado 2025.2  
**FPGA objetivo:** Artix-7 `xc7a100tcsg324-1` (Digilent Nexys4 DDR / Nexys A7-100T)

---

## 1. Estructura del Repositorio

```text
.
├── Actividad_2.1/
│   ├── sum_vector_elements.c.tmpl   # Código C base (N = 64, char)
│   ├── run_hls_sweep.tcl            # Barrido de 16 configuraciones (Tabla 1, 10 ns)
│   ├── run_hls_clock_sweep.tcl      # Barrido de período de reloj (5, 10, 15, 30 ns)
│   └── run_vivado_act2_1.tcl        # Síntesis e implementación OOC en Vivado
└── Actividad_2.2/
    ├── hls/
    │   ├── vector_core.h            # Definición de tipos (ap_uint<10>, ap_uint<32>)
    │   ├── vector_core.cpp          # Núcleo HLS (DotProd y EucDist, N = 1024)
    │   ├── hls_config.h             # Configuración final (PAR_FACTOR=64, SHARED_MUL=1)
    │   ├── tb_vector_core.cpp       # Testbench C++ con golden reference (20 pruebas)
    │   ├── run_hls_final.tcl        # Script para regenerar el RTL final (sol_p64)
    │   └── run_hls_explore.tcl      # Script de exploración de espacio de diseño
    ├── rtl/
    │   ├── top.sv                   # Módulo top (100 MHz, UART, memorias, vector_core, Display)
    │   ├── vector_mem_banks.sv      # 64 bancos x 16 elementos x 10 bits (LUTRAM)
    │   ├── HEX_to_sevenSeg.sv       # Decodificador hexadecimal (0-9, A-F)
    │   ├── segments_display_driver.sv # Driver 8 dígitos hexadecimales (32 bits completos)
    │   ├── RX_Logic.sv / FSM_RX_ctrl.sv
    │   ├── TX_logic.sv / FSM_TX_ctrl.sv
    │   ├── uart_basic.v / uart_rx.v / uart_tx.v / uart_baud_tick_gen.v / data_sync.v
    │   └── counter_Nbit.sv / decoder_3to8.sv / mux_8to1.sv / pulse_generator.sv
    ├── constraints/
    │   └── constraints.xdc          # Pinout Nexys4 DDR y reloj de 100.00 MHz (10.000 ns)
    ├── matlab/
    │   ├── coprocessorTesting.m     # Validación funcional UART (10 pruebas)
    │   ├── command2dev.m            # Envío de comandos (readVec, dotProd, eucDist)
    │   └── write2dev.m              # Transmisión de vectores A y B (1024 x 10 bits)
    └── build_vivado.tcl             # Crea proyecto Vivado, sintetiza, implementa y genera top.bit
```

> **Nota:** Siguiendo las indicaciones de entrega, este repositorio no incluye proyectos de Vivado (`vivado_proj/`), archivos generados por HLS ni bitstreams (`.bit`/`.ltx`). Todo se regenera localmente con los scripts Tcl provistos.

---

## 2. Diseño Final y Justificación de Pragmas (Actividad 2.2)

El núcleo `vector_core` calcula **Producto Punto** (`opcode = 3`) y **Distancia Euclideana** (`opcode = 4`) sobre vectores de `N = 1024` elementos sin signo de `10` bits (`ap_uint<10>`).

* **`#pragma HLS PIPELINE II=1` + `#pragma HLS UNROLL factor=64`:** Procesa `64` pares $(A_i, B_i)$ por ciclo de reloj en `16` iteraciones del lazo principal (`1024 / 64 = 16`), logrando una reducción de latencia de `1031–1039` ciclos (baseline `P=1`) a `25–33` ciclos estimados en HLS (`23–31` ciclos reales en FPGA).
* **`#pragma HLS ARRAY_PARTITION variable=A/B cyclic factor=64 dim=1`:** Divide cada vector en `64` bancos cíclicos de `16` elementos (`1024 / 64 = 16`), eliminando conflictos de puertos de memoria (`HLS 200-448`) y permitiendo en RTL reemplazar los registros SIPO de `20 480` FFs (Tarea 3) por bancos de memoria distribuida (`vector_mem_banks.sv`, `RAM32M`).
* **Compartición del banco de multiplicadores (`USE_SHARED_MUL = 1`):** Multiplexando los operandos antes de multiplicar (`op1 * op2`), ambas operaciones comparten los mismos `64` bloques `DSP48E1` (`26.67%` del dispositivo) y el árbol sumador, ahorrando `3968` LUTs y `1856` FFs frente a ramas separadas (`sol_p64_noshare`) sin penalizar la latencia.
* **Librería `hls::sqrt` (`hls_math.h`):** Calcula la raíz cuadrada entera redondeada sobre el acumulador de `30` bits (`max = 1024 * 1023^2 = 1 071 645 696 < 2^30`) en `8` ciclos adicionales sin consumir DSPs.
* **Display Hexadecimal de 8 dígitos:** Permite mostrar los `32` bits completos (`0x00000000` a `0x3FE00400`) en los 8 displays de 7 segmentos de la Nexys4 DDR sin truncar resultados de `DotProd` (que superan los 8 dígitos decimales).

---

## 3. Métricas de Desempeño y Utilización de Recursos

### Frecuencia y Temporización (Post-Implementación en Vivado)
* **Frecuencia de operación validada:** `100.00 MHz` (período `10.000 ns`, reloj nativo de la Nexys4 DDR).
* **WNS:** `+0.355 ns` (`TNS = 0.000 ns`, `0` endpoints fallidos de `22 681`).
* **WHS:** `+0.056 ns` (`THS = 0.000 ns`).

### Latencia y Throughput del Processing Core (sin overhead UART)
Las métricas fueron obtenidas mediante: (1) reporte estático de síntesis C en Vitis HLS (`vector_core_csynth.rpt`), (2) co-simulación C/RTL (`20/20 PASS`), y (3) medición directa en la Nexys4 DDR mediante `ila_0` (trigger en flanco de subida de `core_ap_start` hasta `core_ap_done` / `core_cycles` a `100.00 MHz`):

| Operación | HLS Est. [ciclos] | Medido ILA [ciclos] | Latencia HW [ns] | Throughput Núcleo [vec/s] |
|---|---|---|---|---|
| `DotProd` (`opcode=3`) | 25 | **23** | **230.0 ns** | $4.35 \times 10^6$ |
| `EucDist` (`opcode=4`) | 33 | **31** | **310.0 ns** | $3.23 \times 10^6$ |

### Utilización de Recursos (Post-Implementación, `xc7a100tcsg324-1`)

| Módulo | LUTs | FFs | BRAM | DSPs |
|---|---|---|---|---|
| `u_vector_core` (HLS estimado) | *6464* | *3666* | *0* | *64* |
| `u_vector_core` (Vivado impl.) | 2668 | 645 | 0 | 64 |
| `MEM_A + MEM_B` (`vector_mem_banks`) | 1511 (1024 LUTRAM) | 1290 | 0 | 0 |
| `u_ila` (`ila_0`) | 890 | 1528 | 2 | 0 |
| `FSM_TX + UART + Display` | 477 | 156 | 0 | 0 |
| **Sistema Completo (`top`)** | **6040 (9.53%)** | **4432 (3.50%)** | **2 (1.48%)** | **64 (26.67%)** |

### Tiempo Estimado de Generación del Bitstream
* **Síntesis + Implementación + `write_bitstream` en Vivado 2025.2:** `~17 minutos` (observado en Intel Core i7-8565U, 8 GB RAM, Windows 10/11).

---

## 4. Instrucciones de Reproducción Local

### Paso 1: Regenerar el RTL del Processing Core (Vitis HLS)
Desde una consola en la carpeta `Actividad_2.2/hls/`:
```powershell
vitis-run --mode hls --tcl run_hls_final.tcl
```
Esto ejecuta la C-simulación (`20/20` pruebas contra la *golden reference*) y genera el código Verilog de `vector_core` en `Actividad_2.2/hls/hls_act2_2/sol_p64/syn/verilog/`, cuyas interfaces coinciden exactamente con la instanciación en `Actividad_2.2/rtl/top.sv`.

### Paso 2: Crear Proyecto, Sintetizar, Implementar y Generar Bitstream (Vivado)
Desde la carpeta `Actividad_2.2/`:
```powershell
vivado -mode batch -source build_vivado.tcl -nojournal -nolog
```
El script crea el proyecto `vivado_proj/coprocessor_t4.xpr`, añade las fuentes RTL y los Verilog generados por HLS, ejecuta síntesis, implementación y `write_bitstream`, y deja los reportes (`util_impl.rpt`, `util_hier_impl.rpt`, `timing_impl.rpt`) junto con `top.bit` en `Actividad_2.2/vivado_out/`. *(Nota: el módulo `ila_0` se utilizó temporalmente para la caracterización de latencia en hardware y fue retirado del diseño final de entrega).*

### Paso 3: Programar la Nexys4 DDR y Verificar en Hardware
1. Conectar la tarjeta Nexys4 DDR por USB y programar `Actividad_2.2/vivado_out/top.bit` junto con `top.ltx` desde **Vivado Hardware Manager**.
2. Abrir `Actividad_2.2/matlab/coprocessorTesting.m` en MATLAB, ajustar la variable `puerto_com` al puerto COM asignado a la placa (ej. `"COM7"`) y ejecutar el script.
   * Resultado esperado: `0` errores en `Memoria A`, `Memoria B`, `Producto Punto` y `Dist. Euclideana` (`100% DE COINCIDENCIA`), con el último resultado visible en formato hexadecimal en los 8 displays de 7 segmentos.
3. Para medir la latencia en hardware con ILA (`hw_ila_1`): configurar el *trigger* en flanco de subida de `core_ap_start == R`, ejecutar `command2dev('dotProd', sp)` o `command2dev('eucDist', sp)` desde MATLAB y leer `core_cycles` / ciclos entre `core_ap_start` y `core_ap_done` (`23` ciclos para `DotProd`, `31` ciclos para `EucDist`).

### Paso 4 (Opcional): Reproducir Exploración de la Actividad 2.1
Desde `Actividad_2.1/`:
```powershell
vitis-run --mode hls --tcl run_hls_sweep.tcl
vitis-run --mode hls --tcl run_hls_clock_sweep.tcl
vivado -mode batch -source run_vivado_act2_1.tcl -nojournal -nolog
```
