# IPD432: Tarea 4 - High-Level Synthesis y Coprocesador Vectorial (Nexys4 DDR)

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
├── Actividad_2.2/
│   ├── hls/
│   │   ├── vector_core.h            # Definición de tipos (ap_uint<10>, ap_uint<32>)
│   │   ├── vector_core.cpp          # Núcleo HLS (DotProd y EucDist, N = 1024)
│   │   ├── hls_config.h             # Configuración final (PAR_FACTOR=64, SHARED_MUL=1)
│   │   ├── tb_vector_core.cpp       # Testbench C++ con golden reference (20 pruebas)
│   │   ├── run_hls_final.tcl        # Script determinista para regenerar sol_p64
│   │   └── run_hls_explore.tcl      # Script de exploración de espacio de diseño
│   ├── rtl/
│   │   ├── top.sv                   # Módulo top (100 MHz, UART, memorias, vector_core, Display)
│   │   ├── vector_mem_banks.sv      # 64 bancos x 16 elementos x 10 bits (LUTRAM)
│   │   ├── HEX_to_sevenSeg.sv       # Decodificador hexadecimal (0-9, A-F)
│   │   ├── segments_display_driver.sv # Driver 8 dígitos hexadecimales (32 bits completos)
│   │   ├── RX_Logic.sv / FSM_RX_ctrl.sv       # Reutilizados de Tarea 3
│   │   ├── TX_logic.sv / FSM_TX_ctrl.sv       # Reutilizados de Tarea 3
│   │   ├── uart_basic.v / uart_rx.v / uart_tx.v / uart_baud_tick_gen.v / data_sync.v
│   │   └── counter_Nbit.sv / decoder_3to8.sv / mux_8to1.sv / pulse_generator.sv
│   ├── constraints/
│   │   └── constraints.xdc          # Pinout Nexys4 DDR y reloj de 100.00 MHz (10.000 ns)
│   ├── matlab/
│   │   ├── coprocessorTesting.m     # Validación funcional UART (10 pruebas)
│   │   ├── command2dev.m            # Envío de comandos (readVec, dotProd, eucDist)
│   │   └── write2dev.m              # Transmisión de vectores A y B (1024 x 10 bits)
│   └── build_vivado.tcl             # Crea proyecto Vivado, sintetiza, implementa y genera top.bit
└── docs/
    ├── dse_pareto.png               # Brecha HLS vs. Vivado (2.1) y Pareto Latencia-DSPs (2.2)
    ├── ila_waveforms.png            # Capturas reales ILA en Nexys4 DDR (23 y 31 ciclos)
    └── resource_breakdown.png       # Comparativa de utilización post-implementación
```

> **Nota:** Siguiendo las indicaciones de entrega, este repositorio no incluye proyectos de Vivado (`vivado_proj/`), archivos RTL generados por HLS ni bitstreams (`.bit`/`.ltx`). Todo se regenera localmente con los scripts Tcl provistos.

---

## 2. Diseño Final y Justificación de Pragmas (Actividad 2.2)

El núcleo `vector_core` calcula exclusivamente **Producto Punto** (`opcode = 3`) y **Distancia Euclideana** (`opcode = 4`) sobre vectores de `N = 1024` elementos sin signo de `10` bits (`ap_uint<10>`).

* **`#pragma HLS PIPELINE II=1` + `#pragma HLS UNROLL factor=64`:** Procesa `64` pares $(A_i, B_i)$ por ciclo de reloj en `16` iteraciones del lazo principal (`1024 / 64 = 16`), reduciendo la latencia de `1031–1039` ciclos (baseline `P=1`) a `25–33` ciclos estimados en HLS (`23–31` ciclos efectivos medidos en FPGA).
* **`#pragma HLS ARRAY_PARTITION variable=A/B cyclic factor=64 dim=1`:** Divide cada vector en `64` bancos cíclicos de `16` elementos (`1024 / 64 = 16`), eliminando conflictos de puertos de memoria (`HLS 200-448`) y permitiendo en RTL reemplazar los registros SIPO de `20 480` FFs (Tarea 3) por bancos de memoria distribuida (`vector_mem_banks.sv`, `RAM32M`).
* **Compartición del banco de multiplicadores (`USE_SHARED_MUL = 1`):** Multiplexando los operandos de `11` bits con signo antes de multiplicar (`op1 * op2`), ambas operaciones comparten los mismos `64` bloques `DSP48E1` (`26.67%` del dispositivo) y evitan que Vitis HLS sintetice `64` multiplicadores `10u×10u` adicionales en LUTs para `DotProd` (como ocurre en `sol_p64_noshare`), ahorrando `3968` LUTs (`-38.0%`) y `1856` FFs (`-33.6%`) sin penalizar la latencia.
* **Librería `hls::sqrt` (`hls_math.h`):** Calcula la raíz cuadrada entera redondeada sobre el acumulador de `30` bits (`max = 1024 * 1023^2 = 1 071 645 696 < 2^30`) en `8` ciclos adicionales sin consumir DSPs.
* **Display Hexadecimal de 8 dígitos:** Muestra los `32` bits completos (`0x00000000` a `0x3FE00400`) en los 8 displays de 7 segmentos de la Nexys4 DDR sin truncar resultados de `DotProd` (que superan 8 dígitos decimales).

![Exploración DSE y Brecha HLS vs Vivado](docs/dse_pareto.png)

---

## 3. Métricas de Desempeño y Utilización de Recursos

### Frecuencia y Temporización (Diseño Final Reproducible, Post-Implementación)
* **Frecuencia de operación validada:** `100.00 MHz` (período `10.000 ns`, reloj nativo de la Nexys4 DDR sin MMCM).
* **WNS:** `+0.338 ns` (`TNS = 0.000 ns`, `0` endpoints fallidos de `18 265`).
* **WHS:** `+0.042 ns` (`THS = 0.000 ns`).

### Latencia y Throughput del Processing Core (sin overhead UART)
Las métricas fueron obtenidas mediante: (1) reporte estático de síntesis C en Vitis HLS (`vector_core_csynth.rpt`), (2) co-simulación C/RTL (`20/20 PASS`, `23` min / `31` max), y (3) medición directa en la Nexys4 DDR mediante la variante instrumentada con `ila_0` (`-tclargs ila`), disparando en flanco de subida de `core_ap_start` hasta `core_ap_done` / `core_result_ap_vld` a `100.00 MHz`. El *throughput* sostenido del núcleo aislado se calcula usando el intervalo de iniciación efectivo $\text{II}_{\text{HW}} = \text{Lat} + 1$ (`24` y `32` ciclos bajo el protocolo no segmentado `ap_ctrl_hs`, es decir, $f_{\text{clk}} / \text{II}_{\text{HW}}$):

| Operación | HLS Est. [ciclos] | Medido ILA [ciclos] | II Efectivo [ciclos] | Latencia HW [ns] | Throughput Núcleo [vec/s] |
|---|---|---|---|---|---|
| `DotProd` (`opcode=3`) | 25 | **23** | **24** | **230.0 ns** | $4.17 \times 10^6$ |
| `EucDist` (`opcode=4`) | 33 | **31** | **32** | **310.0 ns** | $3.13 \times 10^6$ |

![Capturas reales ILA en Nexys4 DDR](docs/ila_waveforms.png)

### Utilización de Recursos (Post-Implementación, `xc7a100tcsg324-1`)

#### Diseño Final Reproducible (`build_vivado.tcl` por defecto, sin ILA)
| Módulo / Etapa | LUTs | FFs | BRAM | DSPs |
|---|---|---|---|---|
| `u_vector_core` (estimado por HLS) | *6464* | *3666* | *0* | *64* |
| *Sistema Final Completo (Vivado Post-Síntesis)* | *4597 (7.25%)* | *2145 (1.69%)* | *0 (0.00%)* | *64 (26.67%)* |
| `u_vector_core` (Vivado impl.)* | 1416 | 645 | 0 | 64 |
| `MEM_A + MEM_B` (`vector_mem_banks`)* | 2644 (1024 LUTRAM) | 1290 | 0 | 0 |
| `FSM_TX + FSM_RX + uart_inst` | 255 | 126 | 0 | 0 |
| `DISPLAY_DRIVER` + lógica `top` | 22 | 81 | 0 | 0 |
| **Sistema Final Completo (Vivado Impl., `top`)** | **4337 (6.84%)** | **2142 (1.69%)** | **0 (0.00%)** | **64 (26.67%)** |

*\*Nota: Sin instanciación del IP `ila_0` (`ENABLE_ILA=0`), Vivado realiza optimización combinacional entre fronteras de jerarquía (`cross-hierarchy optimization`) redistribuyendo lógica de interfaz entre `u_vector_core` y `MEM_A/B`; en conjunto suman `4060 LUTs` y `1935 FFs` (frente a `4179 LUTs` en el build instrumentado con `ila_0`).*

> **Referencia de la variante temporal con ILA (`-tclargs ila`):** Al incluir `ila_0` + `dbg_hub` únicamente para capturar las ondas de la figura superior, el sistema total utiliza `6040 LUTs (9.53%)`, `4432 FFs (3.50%)`, `2 BRAM (1.48%)` y `64 DSPs (26.67%)` con `WNS = +0.355 ns` y `WHS = +0.056 ns`.

![Desglose de Recursos Post-Implementación](docs/resource_breakdown.png)

### Tiempo Estimado de Generación del Bitstream
* **Diseño final limpio (Síntesis + Implementación + `write_bitstream` en Vivado 2025.2):** `~7 minutos` (`426 s` observados en Intel Core i7-8565U, 8 GB RAM, Windows 10/11).
* **Variante con ILA (`-tclargs ila`):** `~17 minutos` (incluye síntesis OOC del IP `ila_0` y `dbg_hub`).

---

## 4. Instrucciones de Reproducción Local

### Paso 1: Regenerar el RTL del Processing Core (Vitis HLS)
Desde una consola con entorno Vitis (`settings64.bat` / `settings64.sh`) en `Actividad_2.2/hls/` (todos los scripts Tcl fijan internamente `cd $base_dir`, por lo que también funcionan invocados desde la raíz del repositorio):
```powershell
vitis-run --mode hls --tcl run_hls_final.tcl
```
El script garantiza la configuración final en `hls_config.h` (`PAR_FACTOR=64`, `USE_PIPELINE=1`, `USE_SHARED_MUL=1`), ejecuta la C-simulación (`20/20` pruebas contra la *golden reference*) y genera los módulos Verilog de `vector_core` en `Actividad_2.2/hls/hls_act2_2/sol_p64/syn/verilog/`, cuyas interfaces (`393` puertos) coinciden exactamente con la instanciación en `Actividad_2.2/rtl/top.sv`.

### Paso 2: Crear Proyecto, Sintetizar, Implementar y Generar Bitstream (Vivado)
Desde la carpeta `Actividad_2.2/`:

* **Opción A (Diseño final limpio, recomendado):** reproduce la tabla de utilización final:
```powershell
vivado -mode batch -source build_vivado.tcl -nojournal -nolog
```
* **Opción B (Variante instrumentada con ILA, opcional):** permite repetir la medición de latencia en hardware:
```powershell
vivado -mode batch -source build_vivado.tcl -nojournal -nolog -tclargs ila
```

El script crea el proyecto `vivado_proj/coprocessor_t4.xpr`, añade las fuentes RTL y los Verilog generados por HLS, ejecuta síntesis, implementación y `write_bitstream`, y guarda los reportes (`util_synth.rpt`, `util_impl.rpt`, `util_hier_impl.rpt`, `timing_impl.rpt`) junto con `top.bit` (y `top.ltx` si se utilizó `-tclargs ila`) en `Actividad_2.2/vivado_out/`.

### Paso 3: Programar la Nexys4 DDR y Verificar en Hardware
1. Conectar la tarjeta Nexys4 DDR por USB, encenderla y abrir **Vivado Hardware Manager** → *Open Target* → *Auto Connect* → clic derecho sobre `xc7a100t_0` → *Program Device*. Seleccionar `Actividad_2.2/vivado_out/top.bit` *(si se compiló la Opción B con ILA, asignar además `Actividad_2.2/vivado_out/top.ltx` en el campo Debug probes file)*.
2. Abrir `Actividad_2.2/matlab/coprocessorTesting.m` en MATLAB, ajustar `puerto_com` al puerto COM asignado a la tarjeta (ej. `"COM7"`, verificable en el Administrador de Dispositivos de Windows) y ejecutar el script.
   * **Resultado esperado:** `0` errores en `Memoria A`, `Memoria B`, `Producto Punto` y `Dist. Euclideana` (`100% DE COINCIDENCIA`), con el último resultado desplegado en formato hexadecimal completo de 8 dígitos en los displays de 7 segmentos de la Nexys4 DDR.
3. *(Solo Opción B con `-tclargs ila`)* En **Vivado Hardware Manager**, abrir la pestaña `hw_ila_1`, añadir `core_ap_start` en *Trigger Setup* con operador `==` y valor `R` (flanco de subida), presionar *Run Trigger*, ejecutar `command2dev('dotProd', sp)` o `command2dev('eucDist', sp)` desde MATLAB y leer `core_cycles` (en radix *Unsigned* o *Hex*) junto con la distancia entre `core_ap_start` y `core_ap_done` (`23` ciclos / `0x17` / `230.0 ns` para `DotProd`, `31` ciclos / `0x1F` / `310.0 ns` para `EucDist`).

### Paso 4 (Opcional): Reproducir Exploración de la Actividad 2.1
Desde `Actividad_2.1/`:
```powershell
vitis-run --mode hls --tcl run_hls_sweep.tcl
vitis-run --mode hls --tcl run_hls_clock_sweep.tcl
vivado -mode batch -source run_vivado_act2_1.tcl -nojournal -nolog
```
