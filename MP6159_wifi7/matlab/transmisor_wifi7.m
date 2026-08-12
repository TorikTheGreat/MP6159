function [tx_waveform, datos_psdu, info_tx] = transmisor_wifi7(p, cfgEHT)
%TRANSMISOR_WIFI7 Genera una PPDU EHT conforme a la configuracion del proyecto.
%   La PSDU se dimensiona con psduLength(cfgEHT) y se genera mediante
%   wlanWaveformGenerator.

% Verificaciones basicas de consistencia con la configuracion comun.
if ~strcmp(cfgEHT.ChannelBandwidth, p.chanBW)
    error('WiFi7:Tx:AnchoBanda', ...
        'El ancho de banda de cfgEHT no coincide con project_config.');
end

if cfgEHT.NumTransmitAntennas ~= p.numTxAntennas
    error('WiFi7:Tx:AntenasTx', ...
        'La cantidad de antenas Tx no coincide con project_config.');
end

if cfgEHT.User{1}.NumSpaceTimeStreams ~= p.numSTS
    error('WiFi7:Tx:Streams', ...
        'La cantidad de streams espaciales no coincide con project_config.');
end

if cfgEHT.User{1}.MCS ~= p.mcs
    error('WiFi7:Tx:MCS', ...
        'El MCS de cfgEHT no coincide con project_config.');
end

if abs(double(cfgEHT.GuardInterval) - double(p.guardInterval)) > 1e-12
    error('WiFi7:Tx:GI', ...
        'El Guard Interval de cfgEHT no coincide con project_config.');
end

% APEPLength y PSDU NO son la misma longitud en EHT.
apep_bytes = double(cfgEHT.User{1}.APEPLength);
psdu_bytes = double(psduLength(cfgEHT));

% El proyecto utiliza un solo usuario EHT.
if numel(psdu_bytes) ~= 1
    error('WiFi7:Tx:Usuarios', ...
        'Esta integracion espera exactamente un usuario EHT.');
end

num_bits_psdu = psdu_bytes * 8;

% Generacion del PSDU completo que requiere wlanWaveformGenerator.
datos_psdu = randi([0 1], num_bits_psdu, 1);

% Generacion de la forma de onda conforme a cfgEHT.
tx_waveform = wlanWaveformGenerator(datos_psdu, cfgEHT);

% Informacion de la forma de onda transmitida.
fs = wlanSampleRate(cfgEHT);

info_tx = struct();
info_tx.apep_bytes = apep_bytes;
info_tx.psdu_bytes = psdu_bytes;
info_tx.num_bits_psdu = num_bits_psdu;
info_tx.fs = fs;
info_tx.num_muestras = size(tx_waveform, 1);
info_tx.num_antenas_tx = size(tx_waveform, 2);
info_tx.duracion_ppdu_s = double(info_tx.num_muestras) / double(fs);
end
