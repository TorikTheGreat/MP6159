function [rx_waveform, chanInfo, info_canal] = canal_wifi7(tx_waveform, p, cfgEHT)
%CANAL_WIFI7 Aplica el canal TGax a la PPDU EHT.
%   Agrega padding, reinicia el canal para una nueva realizacion y devuelve
%   la forma de onda recibida sin ruido AWGN.

% Verificar interfaz del transmisor.
if size(tx_waveform,2) ~= cfgEHT.NumTransmitAntennas
    error('WiFi7:Canal:AntenasTx', ...
        ['La forma de onda tiene %d columnas, pero cfgEHT espera %d ' ...
         'antenas transmisoras.'], ...
        size(tx_waveform,2), cfgEHT.NumTransmitAntennas);
end

if any(~isfinite(tx_waveform(:)))
    error('WiFi7:Canal:TxNoFinito', ...
        'La forma de onda de entrada contiene NaN o Inf.');
end

% Crear el canal TGax.
[chan, chanInfo] = channel_config(p, cfgEHT);

% Padding para deteccion del paquete y absorcion del retardo del canal.
prePad  = p.prePadSamples;
postPad = p.postPadSamples;

tx_padded = [ ...
    zeros(prePad, cfgEHT.NumTransmitAntennas); ...
    tx_waveform; ...
    zeros(postPad, cfgEHT.NumTransmitAntennas)];

% Una realizacion de canal para este paquete.
reset(chan);
rx_waveform = chan(tx_padded);

% Validaciones de la salida.
if size(rx_waveform,2) ~= p.numRxAntennas
    error('WiFi7:Canal:AntenasRx', ...
        ['El canal produjo %d columnas, pero project_config espera %d ' ...
         'antenas receptoras.'], ...
        size(rx_waveform,2), p.numRxAntennas);
end

if any(~isfinite(rx_waveform(:)))
    error('WiFi7:Canal:RxNoFinito', ...
        'La salida del canal contiene NaN o Inf.');
end

if ~any(abs(rx_waveform(:)) > 0)
    error('WiFi7:Canal:SalidaNula', ...
        'La salida del canal es completamente nula.');
end

% Comprobar que el padding final cubra el retardo de propagacion modelado.
fs = wlanSampleRate(cfgEHT);
maxDelaySamples = ceil((chanInfo.maxDelay_ns*1e-9) * fs);
filterDelaySamples = double(chanInfo.ChannelFilterDelay);
requiredTailSamples = maxDelaySamples + filterDelaySamples;

if postPad < requiredTailSamples
    error('WiFi7:Canal:PaddingInsuficiente', ...
        ['postPadSamples=%d no cubre el retardo estimado del canal (%d ' ...
         'muestras = multipath + filtro).'], ...
        postPad, requiredTailSamples);
end

% Informacion del canal.
info_canal = struct();
info_canal.fs = fs;
info_canal.prePadSamples = prePad;
info_canal.postPadSamples = postPad;
info_canal.maxDelaySamples = maxDelaySamples;
info_canal.filterDelaySamples = filterDelaySamples;
info_canal.requiredTailSamples = requiredTailSamples;
info_canal.txSamples = size(tx_waveform,1);
info_canal.txPaddedSamples = size(tx_padded,1);
info_canal.rxSamples = size(rx_waveform,1);
info_canal.numTxAntennas = size(tx_waveform,2);
info_canal.numRxAntennas = size(rx_waveform,2);
info_canal.txMeanPower = mean(abs(tx_waveform(:)).^2);
info_canal.rxMeanPower = mean(abs(rx_waveform(:)).^2);
end
