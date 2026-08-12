function [rx_psdu, info_rx] = receptor_datos(rx_sync, cfgEHT)
%RECEPTOR_DATOS Recupera la PSDU de una PPDU EHT sincronizada.
%   Incluye estimacion de canal con EHT-LTF, demodulacion EHT-Data,
%   seguimiento de pilotos, estimacion de ruido, ecualizacion MIMO y
%   recuperacion de bits.

if ~isstruct(rx_sync) || ~isfield(rx_sync,'rxPPDU')
    error('WiFi7:RxDatos:Entrada', ...
        'rx_sync debe ser la salida de receptor_sincronizacion.m.');
end

rxPPDU = rx_sync.rxPPDU;
ind = wlanFieldIndices(cfgEHT);
ofdmInfo = wlanEHTOFDMInfo('EHT-Data', cfgEHT);

if size(rxPPDU,1) < ind.EHTData(2)
    error('WiFi7:RxDatos:PPDUCorta', ...
        'La PPDU sincronizada no contiene el campo EHT-Data completo.');
end

if any(~isfinite(rxPPDU(:)))
    error('WiFi7:RxDatos:EntradaNoFinita', ...
        'La PPDU sincronizada contiene NaN o Inf.');
end

%% 1. EHT-LTF: demodulacion y estimacion del canal
rxEHTLTF = rxPPDU(ind.EHTLTF(1):ind.EHTLTF(2),:);

ehtLTFDemod = wlanEHTDemodulate( ...
    rxEHTLTF, ...
    'EHT-LTF', ...
    cfgEHT);

[chanEst, pilotEst] = wlanEHTLTFChannelEstimate( ...
    ehtLTFDemod, ...
    cfgEHT);

%% 2. EHT-Data: demodulacion
rxData = rxPPDU(ind.EHTData(1):ind.EHTData(2),:);

demodSym = wlanEHTDemodulate( ...
    rxData, ...
    'EHT-Data', ...
    cfgEHT);

%% 3. Seguimiento del error de fase mediante pilotos
demodSym = wlanEHTTrackPilotError( ...
    demodSym, ...
    chanEst, ...
    cfgEHT, ...
    'EHT-Data');

%% 4. Estimacion de potencia de ruido
nVarEst = wlanEHTDataNoiseEstimate( ...
    demodSym(ofdmInfo.PilotIndices,:,:), ...
    pilotEst, ...
    cfgEHT);

nVarEst = max(double(nVarEst), 1e-12);

%% 5. Extraer subportadoras de datos
demodDataSym = demodSym(ofdmInfo.DataIndices,:,:);
chanEstData = chanEst(ofdmInfo.DataIndices,:,:);

%% 6. Ecualizacion MIMO
[eqSym, csi] = wlanEHTEqualize( ...
    demodDataSym, ...
    chanEstData, ...
    nVarEst, ...
    cfgEHT, ...
    'EHT-Data');

%% 7. Recuperacion del PSDU
rx_psdu = wlanEHTDataBitRecover( ...
    eqSym, ...
    nVarEst, ...
    csi, ...
    cfgEHT);

rx_psdu = rx_psdu(:);

if isempty(rx_psdu)
    error('WiFi7:RxDatos:PSDUVacia', ...
        'El receptor no recupero bits PSDU.');
end

if any(~isfinite(double(rx_psdu)))
    error('WiFi7:RxDatos:PSDUNoFinita', ...
        'La PSDU recuperada contiene valores no finitos.');
end

%% Informacion del receptor
info_rx = struct();
info_rx.noiseVariance = nVarEst;
info_rx.numBitsRecovered = numel(rx_psdu);
info_rx.numBytesRecovered = numel(rx_psdu)/8;
info_rx.numRxAntennas = size(rxPPDU,2);
info_rx.numSpatialStreams = cfgEHT.User{1}.NumSpaceTimeStreams;
info_rx.channelEstimateSize = size(chanEst);
info_rx.equalizedSymbolsSize = size(eqSym);
info_rx.numDataSubcarriers = numel(ofdmInfo.DataIndices);
info_rx.numPilotSubcarriers = numel(ofdmInfo.PilotIndices);
end
