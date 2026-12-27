% =========================================================================
% coprocessorTesting.m - Script de verificacion funcional via UART (Tarea 4)
% Prueba readVec (A y B), DotProd y EucDist sobre 10 pares de vectores de
% 1024 elementos de 10 bits [0, 1023] contra referencia exacta en MATLAB.
% =========================================================================
clear all; close all; clc;

N_ELEMENTS = 1024;
BIT_WIDTH  = 10;
NUM_TESTS  = 10;
puerto_com = "COM7"; % Ajustar segun el puerto COM asignado a la Nexys4 DDR
baud_rate  = 115200;

if ~isempty(serialportfind)
    delete(serialportfind);
end

COM_port = serialport(puerto_com, baud_rate, "Timeout", 5);
flush(COM_port); pause(0.5);

err_A = 0; err_B = 0; err_Dot = 0; err_Euc = 0;
calc_err = @(X, Y) if_else_sim(length(X) == length(Y), sum(abs(X - Y)), Inf);

fprintf('Ejecutando %d iteraciones de prueba (Tarea 4)...\n', NUM_TESTS);

for i = 1:NUM_TESTS
    if i == 1
        A = zeros(N_ELEMENTS, 1);
        B = zeros(N_ELEMENTS, 1);
    elseif i == 2
        A = ones(N_ELEMENTS, 1) * (2^BIT_WIDTH - 1);
        B = ones(N_ELEMENTS, 1) * (2^BIT_WIDTH - 1);
    elseif i == 3
        A = ones(N_ELEMENTS, 1) * (2^BIT_WIDTH - 1);
        B = zeros(N_ELEMENTS, 1);
    else
        A = randi([0, 2^BIT_WIDTH - 1], N_ELEMENTS, 1);
        B = randi([0, 2^BIT_WIDTH - 1], N_ELEMENTS, 1);
    end

    hA = fopen('vectorA.txt', 'w'); fprintf(hA, '%i\n', A); fclose(hA);
    hB = fopen('vectorB.txt', 'w'); fprintf(hB, '%i\n', B); fclose(hB);

    write2dev('vectorA.txt', 'BRAMA', COM_port);
    write2dev('vectorB.txt', 'BRAMB', COM_port);

    VecA_dev = command2dev('readVec', 'BRAMA', COM_port);
    VecB_dev = command2dev('readVec', 'BRAMB', COM_port);
    Dot_dev  = command2dev('dotProd', COM_port);
    Euc_dev  = command2dev('eucDist', COM_port);

    GT_Dot = sum(A .* B);
    GT_Euc = round(sqrt(sum((A - B).^2)));

    err_A   = err_A   + calc_err(A, VecA_dev);
    err_B   = err_B   + calc_err(B, VecB_dev);
    err_Dot = err_Dot + abs(GT_Dot - Dot_dev);
    err_Euc = err_Euc + abs(GT_Euc - Euc_dev);
end

fprintf('\n=========================================\n');
fprintf('RESULTADOS DE VERIFICACION (TAREA 4):\n');
fprintf('=========================================\n');
fprintf('Memoria A (readVec)      : %d errores\n', err_A);
fprintf('Memoria B (readVec)      : %d errores\n', err_B);
fprintf('Producto Punto (dotProd) : %d errores\n', err_Dot);
fprintf('Dist. Euclideana (eucDist): %d errores\n', err_Euc);
fprintf('=========================================\n');

if (err_A == 0 && err_B == 0 && err_Dot == 0 && err_Euc == 0)
    fprintf('>>> VERIFICACION EXITOSA: 100%% DE COINCIDENCIA! <<<\n\n');
else
    fprintf('>>> ADVERTENCIA: Se detectaron discrepancias. <<<\n\n');
end

delete(COM_port);

function out = if_else_sim(condition, val_true, val_false)
    if condition, out = val_true; else, out = val_false; end
end
