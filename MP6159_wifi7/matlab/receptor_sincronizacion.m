function rx_sync = receptor_sincronizacion(rx_waveform, cfgEHT)
%RECEPTOR_SINCRONIZACION Detecta y sincroniza una PPDU EHT.
%   Realiza deteccion de paquete, correccion de CFO grueso y fino,
%   sincronizacion temporal y recorte de la PPDU.

fs = wlanSampleRate(cfgEHT);
chanBW = cfgEHT.ChannelBandwidth;
ind = wlanFieldIndices(cfgEHT);

if size(rx_waveform,2) < 1
    error('WiFi7:RxSync:SinAntenas', 'La senal Rx no contiene antenas.');
end

if any(~isfinite(rx_waveform(:)))
    error('WiFi7:RxSync:EntradaNoFinita', ...
        'La senal Rx contiene NaN o Inf.');
end

% 1. Deteccion gruesa de paquete.
coarsePktOffset = wlanPacketDetect(rx_waveform, chanBW);
if isempty(coarsePktOffset)
    error('WiFi7:RxSync:NoDetectado', ...
        'wlanPacketDetect no encontro una PPDU EHT.');
end

% 2. CFO grueso usando L-STF.
lstfIdx = coarsePktOffset + (ind.LSTF(1):ind.LSTF(2));
if lstfIdx(1) < 1 || lstfIdx(end) > size(rx_waveform,1)
    error('WiFi7:RxSync:LSTFFueraRango', ...
        'El campo L-STF quedo fuera del rango recibido.');
end

rxLSTF = rx_waveform(lstfIdx,:);
coarseFreqOff = wlanCoarseCFOEstimate(rxLSTF, chanBW);
rx_coarse = frequencyOffset(rx_waveform, fs, -coarseFreqOff);

% 3. Sincronizacion fina en tiempo usando preambulo Non-HT.
nonHTidx = coarsePktOffset + (ind.LSTF(1):ind.LSIG(2));
if nonHTidx(1) < 1 || nonHTidx(end) > size(rx_coarse,1)
    error('WiFi7:RxSync:NonHTFueraRango', ...
        'Los campos Non-HT quedaron fuera del rango recibido.');
end

nonHT = rx_coarse(nonHTidx,:);
finePktOffset = wlanSymbolTimingEstimate(nonHT, chanBW);
pktOffset = coarsePktOffset + finePktOffset;

if pktOffset < 0 || (pktOffset + ind.EHTData(2)) > size(rx_coarse,1)
    error('WiFi7:RxSync:OffsetInvalido', ...
        ['Offset final invalido. coarse=%d, fine=%d, total=%d, ' ...
         'muestras Rx=%d.'], ...
        coarsePktOffset, finePktOffset, pktOffset, size(rx_coarse,1));
end

% 4. CFO fino usando L-LTF.
lltfIdx = pktOffset + (ind.LLTF(1):ind.LLTF(2));
if lltfIdx(1) < 1 || lltfIdx(end) > size(rx_coarse,1)
    error('WiFi7:RxSync:LLTFFueraRango', ...
        'El campo L-LTF quedo fuera del rango recibido.');
end

rxLLTF = rx_coarse(lltfIdx,:);
fineFreqOff = wlanFineCFOEstimate(rxLLTF, chanBW);
rx_corrected = frequencyOffset(rx_coarse, fs, -fineFreqOff);

% 5. Recortar PPDU sincronizada completa.
ppduIdx = pktOffset + (1:ind.EHTData(2));
rxPPDU = rx_corrected(ppduIdx,:);

rx_sync = struct();
rx_sync.fs = fs;
rx_sync.channelBandwidth = chanBW;
rx_sync.coarsePacketOffset = coarsePktOffset;
rx_sync.finePacketOffset = finePktOffset;
rx_sync.packetOffset = pktOffset;
rx_sync.packetStartSample = pktOffset + 1;
rx_sync.packetEndSample = pktOffset + ind.EHTData(2);
rx_sync.coarseCFO_Hz = coarseFreqOff;
rx_sync.fineCFO_Hz = fineFreqOff;
rx_sync.totalCFO_Hz = coarseFreqOff + fineFreqOff;
rx_sync.rxCorrected = rx_corrected;
rx_sync.rxPPDU = rxPPDU;
rx_sync.numSamplesPPDU = size(rxPPDU,1);
rx_sync.numRxAntennas = size(rxPPDU,2);
rx_sync.fieldIndices = ind;
end
