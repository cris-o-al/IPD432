function write2dev(filename, target, sp)
% WRITE2DEV Transmite un vector de datos a la FPGA via UART.
%
% Argumentos:
%   filename : String con el nombre del archivo de texto.
%   target   : String indicando el destino ('BRAMA' o 'BRAMB').
%   sp       : Objeto serialport activo.

if ~isfile(filename)
    error('Archivo no encontrado: %s', filename);
end

data = load(filename);
N = length(data);

if N ~= 1024
    error('Dimension de vector incorrecta. Se esperan 1024 elementos (leidos: %d).', N);
end

% Asignacion de OpCode
switch upper(target)
    case 'BRAMA'
        opcode = uint8(1);
    case 'BRAMB'
        opcode = uint8(2);
    otherwise
        error('Target invalido. Valores permitidos: ''BRAMA'' o ''BRAMB''.');
end

% Empaquetado Big-Endian (10 bits a 2 bytes)
data_u16 = uint16(data(:)');
payload = zeros(1, 2 * N, 'uint8');
payload(1:2:end) = uint8(bitshift(data_u16, -8)); % MSB
payload(2:2:end) = uint8(bitand(data_u16, 255));  % LSB

% Transmision
write(sp, [opcode, payload], "uint8");
pause(0.2); 
end