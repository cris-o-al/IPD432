function result = command2dev(cmd, varargin)
% COMMAND2DEV Envia instrucciones de ejecucion o lectura al coprocesador (Tarea 4).
%
% Uso:
%   Vec = command2dev('readVec', 'BRAMA', sp)
%   Val = command2dev('dotProd', sp)
%   Val = command2dev('eucDist', sp)

if strcmpi(cmd, 'readVec')
    target = varargin{1};
    sp     = varargin{2};
    opcode = if_else_sim(strcmpi(target, 'BRAMA'), uint8(3), uint8(4));
    bytes_to_read = 2048;
    is_scalar = false;
elseif strcmpi(cmd, 'dotProd')
    sp = varargin{1};
    opcode = uint8(8);
    bytes_to_read = 4;
    is_scalar = true;
elseif strcmpi(cmd, 'eucDist')
    sp = varargin{1};
    opcode = uint8(9);
    bytes_to_read = 4;
    is_scalar = true;
else
    error('Comando no soportado en Tarea 4: %s', cmd);
end

write(sp, opcode, "uint8");
raw_bytes = read(sp, bytes_to_read, "uint8");

if is_scalar
    b3 = uint32(raw_bytes(1)); b2 = uint32(raw_bytes(2));
    b1 = uint32(raw_bytes(3)); b0 = uint32(raw_bytes(4));
    val_u32 = bitor(bitshift(b3, 24), bitor(bitshift(b2, 16), bitor(bitshift(b1, 8), b0)));
    result = double(val_u32);
else
    high_bytes = uint16(raw_bytes(1:2:end));
    low_bytes  = uint16(raw_bytes(2:2:end));
    vector_u16 = bitor(bitshift(high_bytes, 8), low_bytes);
    result = double(vector_u16(:));
end
end

function out = if_else_sim(condition, val_true, val_false)
    if condition, out = val_true; else, out = val_false; end
end
