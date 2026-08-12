function r = simular_paquete(chan, p, cfgEHT, snrDB)
%SIMULAR_PAQUETE Ejecuta un paquete EHT de extremo a extremo.
%   Un paquete que no pueda detectarse, sincronizarse o recuperarse se
%   contabiliza como error de paquete durante el barrido PER.

% Estructura de salida con valores seguros por defecto.
r = struct();
r.packetError = true;
r.recovered = false;
r.bitErrors = NaN;
r.comparedBits = 0;
r.txBits = 0;
r.rxBits = 0;
r.failureIdentifier = '';
r.failureMessage = '';
r.packetOffset = NaN;
r.totalCFO_Hz = NaN;
r.noiseVariance = NaN;
r.snrAwgn_dB = NaN;

%% 1. Transmisor
[tx_waveform, tx_psdu, info_tx] = transmisor_wifi7(p, cfgEHT);
r.txBits = numel(tx_psdu);

%% 2. Padding y canal TGax
tx_padded = [ ...
    zeros(p.prePadSamples, cfgEHT.NumTransmitAntennas); ...
    tx_waveform; ...
    zeros(p.postPadSamples, cfgEHT.NumTransmitAntennas)];

reset(chan);
rx_canal = chan(tx_padded);

if size(rx_canal,2) ~= p.numRxAntennas
    error('WiFi7:Sweep:AntenasRx', ...
        'El canal produjo %d Rx; se esperaban %d.', ...
        size(rx_canal,2), p.numRxAntennas);
end

%% 3. AWGN
[rx_ruidosa, info_ruido] = aplicar_awgn( ...
    rx_canal, snrDB, cfgEHT);

r.snrAwgn_dB = info_ruido.snrAwgn_dB;

%% 4. Receptor
% En un barrido PER es normal que un paquete a SNR bajo no pueda ser
% detectado, sincronizado o recuperado. Eso cuenta como error de paquete.
try
    rx_sync = receptor_sincronizacion(rx_ruidosa, cfgEHT);
    [rx_psdu, info_rx] = receptor_datos(rx_sync, cfgEHT);

    r.recovered = true;
    r.rxBits = numel(rx_psdu);
    r.packetOffset = rx_sync.packetOffset;
    r.totalCFO_Hz = rx_sync.totalCFO_Hz;
    r.noiseVariance = info_rx.noiseVariance;

    nCompare = min(numel(tx_psdu), numel(rx_psdu));

    bitErrors = sum( ...
        tx_psdu(1:nCompare) ~= rx_psdu(1:nCompare));

    % Si por cualquier razon la longitud no coincide, cada bit faltante o
    % adicional se contabiliza como error.
    bitErrors = bitErrors + ...
        abs(numel(tx_psdu) - numel(rx_psdu));

    r.bitErrors = double(bitErrors);
    r.comparedBits = numel(tx_psdu);
    r.packetError = bitErrors > 0;

catch ME
    % Cualquier imposibilidad de recuperar el paquete cuenta para PER.
    % Se conserva el identificador/mensaje para que el usuario pueda
    % distinguir degradacion de canal de un problema de software.
    r.packetError = true;
    r.recovered = false;
    r.failureIdentifier = ME.identifier;
    r.failureMessage = ME.message;
end

% Informacion basica de la PPDU.
r.ppduDuration_s = info_tx.duracion_ppdu_s;
r.apepBytes = info_tx.apep_bytes;
r.psduBytes = info_tx.psdu_bytes;
end
