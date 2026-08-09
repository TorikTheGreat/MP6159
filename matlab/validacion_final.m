% =========================================================================
% ROL C - VALIDACION Wi-Fi 7 / IEEE 802.11be
% Equipo 4 - Interfaces de Comunicaciones
%
% Metricas:
%   - PER vs SNR
%   - BER vs SNR
%   - Throughput util vs SNR
%   - Eficiencia espectral
%
% Escenario:
%   Wi-Fi 7 / EHT MU
%   CBW80
%   MCS 10
%   4 antenas Tx
%   2 antenas Rx
%   2 spatial streams
%   TGax Model-D
%   Distancia = 11 m
% =========================================================================

clear;
close all;
clc;

%% 1. CONFIGURACION DEL TRANSMISOR

transmisor;
close all;

% Obtener longitud PSDU desde la configuracion EHT
clear psduLength

fs = wlanSampleRate(cfgEHT);
chanBW = cfgEHT.ChannelBandwidth;

ind = wlanFieldIndices(cfgEHT);
ofdmInfo = wlanEHTOFDMInfo('EHT-Data', cfgEHT);

% Longitud del PSDU
psduBytes = double(psduLength(cfgEHT));
numPSDUBits = psduBytes * 8;

% Longitud de datos utiles
apepBytes = double(cfgEHT.User{1}.APEPLength);
numUsefulBits = apepBytes * 8;

fprintf('\n');
fprintf('============================================================\n');
fprintf(' VALIDACION Wi-Fi 7 / IEEE 802.11be\n');
fprintf('============================================================\n');

fprintf('Canal                 : %s\n', chanBW);
fprintf('MCS                   : %d\n', cfgEHT.User{1}.MCS);
fprintf('APEPLength             : %d bytes\n', apepBytes);
fprintf('PSDU                   : %d bytes\n', psduBytes);
fprintf('Bits PSDU              : %d bits\n', numPSDUBits);
fprintf('Bits utiles APEP       : %d bits\n', numUsefulBits);
fprintf('Antenas Tx             : %d\n', cfgEHT.NumTransmitAntennas);
fprintf('Streams espaciales     : %d\n', ...
    cfgEHT.User{1}.NumSpaceTimeStreams);

%% 2. CONFIGURACION DEL CANAL

p.chanBW             = chanBW;
p.numRxAntennas      = 2;
p.delayProfile       = 'Model-D';
p.txRxDistance       = 11;
p.carrierFrequency   = 5.29e9;
p.environmentalSpeed = 0.089;
p.largeScaleFading   = 'None';
p.fluorescentEffect  = false;

[chan, chanInfo] = channel_config(p, cfgEHT);

fprintf('\n');
fprintf('Canal TGax             : %s\n', p.delayProfile);
fprintf('Distancia              : %.1f m\n', p.txRxDistance);
fprintf('Frecuencia portadora   : %.2f GHz\n', ...
    p.carrierFrequency/1e9);
fprintf('Antenas Rx             : %d\n', p.numRxAntennas);

%% 3. RANGO DE SNR

% Rango de SNR para MCS 10
snrRange = 35:2.5:45;

maxNumErrors  = 20;
maxNumPackets = 100;

fprintf('\n');
fprintf('SNR evaluados          : ');
fprintf('%.1f ', snrRange);
fprintf('dB\n');

fprintf('Max. errores por SNR   : %d\n', maxNumErrors);
fprintf('Max. paquetes por SNR  : %d\n', maxNumPackets);

%% 4. DURACION DEL PPDU Y REFERENCIA IDEAL

% PSDU de referencia
txTemplateBits = zeros(numPSDUBits,1);

txTemplate = wlanWaveformGenerator( ...
    txTemplateBits, cfgEHT);

% Duracion del PPDU
ppduDuration = double(size(txTemplate,1)) / double(fs);

% Throughput util
idealThroughput = ...
    double(numUsefulBits) / ppduDuration;

% Ancho de banda
bwMHz = str2double( ...
    regexp(chanBW,'\d+','match','once'));

bwHz = bwMHz * 1e6;

idealSpectralEfficiency = ...
    idealThroughput / bwHz;

fprintf('\n');
fprintf('Duracion PPDU          : %.2f us\n', ...
    ppduDuration*1e6);

fprintf('Throughput util ideal  : %.2f Mbps\n', ...
    idealThroughput/1e6);

fprintf('Eficiencia ideal       : %.3f bits/s/Hz\n', ...
    idealSpectralEfficiency);

%% 5. VARIABLES DE RESULTADOS

numSNR = numel(snrRange);

PER = zeros(1,numSNR);
BER = nan(1,numSNR);
throughput = zeros(1,numSNR);
spectralEfficiency = zeros(1,numSNR);

packetsTested = zeros(1,numSNR);
packetsCorrect = zeros(1,numSNR);

%% 6. SEMILLA DE SIMULACION

rng(99,'twister');

%% 7. SIMULACION

for iSNR = 1:numSNR

    snrDB = snrRange(iSNR);

    % Conversion de SNR para AWGN
    snrValue = convertSNR( ...
        snrDB, ...
        'snrsc', ...
        'snr', ...
        'FFTLength',ofdmInfo.FFTLength, ...
        'NumActiveSubcarriers',ofdmInfo.NumTones);

    fprintf('\n');
    fprintf('============================================================\n');
    fprintf(' SNR = %.1f dB\n', snrDB);
    fprintf('============================================================\n');

    numPacketErrors = 0;
    numPackets = 0;

    totalBitErrors = 0;
    totalComparedBits = 0;

    while numPackets < maxNumPackets && ...
          numPacketErrors < maxNumErrors

        numPackets = numPackets + 1;

        %% 7.1 PSDU

        txPSDU = randi([0 1],numPSDUBits,1);

        %% 7.2 GENERACION DE PPDU

        tx = wlanWaveformGenerator( ...
            txPSDU,cfgEHT);

        % Margen previo para sincronizacion
        prePadSamples = 20;

        % Margen final para retardo del canal
        postPadSamples = 50;

        txPad = [ ...
            zeros(prePadSamples,cfgEHT.NumTransmitAntennas);
            tx;
            zeros(postPadSamples,cfgEHT.NumTransmitAntennas)];

        %% 7.3 CANAL

        reset(chan);
        rx = chan(txPad);

        %% 7.4 RUIDO AWGN

        rx = awgn(rx,snrValue);

        %% 7.5 DETECCION DE PAQUETE

        coarsePktOffset = wlanPacketDetect( ...
            rx,chanBW);

        if isempty(coarsePktOffset)

            numPacketErrors = ...
                numPacketErrors + 1;

            fprintf('Paquete %3d: NO DETECTADO\n', ...
                numPackets);

            continue;

        end

        %% 7.6 ESTIMACION CFO GRUESO

        lstfIdx = coarsePktOffset + ...
            (ind.LSTF(1):ind.LSTF(2));

        if lstfIdx(1) < 1 || ...
           lstfIdx(end) > size(rx,1)

            numPacketErrors = ...
                numPacketErrors + 1;

            fprintf('Paquete %3d: L-STF FUERA DE RANGO\n', ...
                numPackets);

            continue;

        end

        rxLSTF = rx(lstfIdx,:);

        coarseFreqOff = ...
            wlanCoarseCFOEstimate( ...
            rxLSTF,chanBW);

        rx = frequencyOffset( ...
            rx,fs,-coarseFreqOff);

        %% 7.7 SINCRONIZACION

        nonHTidx = coarsePktOffset + ...
            (ind.LSTF(1):ind.LSIG(2));

        if nonHTidx(1) < 1 || ...
           nonHTidx(end) > size(rx,1)

            numPacketErrors = ...
                numPacketErrors + 1;

            fprintf('Paquete %3d: NON-HT FUERA DE RANGO\n', ...
                numPackets);

            continue;

        end

        nonHT = rx(nonHTidx,:);

        finePktOffset = ...
            wlanSymbolTimingEstimate( ...
            nonHT,chanBW);

        pktOffset = ...
            coarsePktOffset + finePktOffset;

        if pktOffset < 0 || ...
           (pktOffset + ind.EHTData(2)) > size(rx,1)

            numPacketErrors = ...
                numPacketErrors + 1;

            fprintf(['Paquete %3d: OFFSET INVALIDO ' ...
                     '(coarse=%d fine=%d total=%d)\n'], ...
                numPackets, ...
                coarsePktOffset, ...
                finePktOffset, ...
                pktOffset);

            continue;

        end

        %% 7.8 ESTIMACION CFO FINO

        rxLLTF = rx( ...
            pktOffset + ...
            (ind.LLTF(1):ind.LLTF(2)),:);

        fineFreqOff = ...
            wlanFineCFOEstimate( ...
            rxLLTF,chanBW);

        rx = frequencyOffset( ...
            rx,fs,-fineFreqOff);

        %% 7.9 ESTIMACION DEL CANAL

        rxEHTLTF = rx( ...
            pktOffset + ...
            (ind.EHTLTF(1):ind.EHTLTF(2)),:);

        ehtLTFDemod = wlanEHTDemodulate( ...
            rxEHTLTF, ...
            'EHT-LTF', ...
            cfgEHT);

        [chanEst,pilotEst] = ...
            wlanEHTLTFChannelEstimate( ...
            ehtLTFDemod,cfgEHT);

        %% 7.10 DEMODULACION EHT-DATA

        rxData = rx( ...
            pktOffset + ...
            (ind.EHTData(1):ind.EHTData(2)),:);

        demodSym = wlanEHTDemodulate( ...
            rxData, ...
            'EHT-Data', ...
            cfgEHT);

        %% 7.11 SEGUIMIENTO DE FASE

        demodSym = wlanEHTTrackPilotError( ...
            demodSym, ...
            chanEst, ...
            cfgEHT, ...
            'EHT-Data');

        %% 7.12 ESTIMACION DE RUIDO

        nVarEst = wlanEHTDataNoiseEstimate( ...
            demodSym(ofdmInfo.PilotIndices,:,:), ...
            pilotEst, ...
            cfgEHT);

        nVarEst = max( ...
            double(nVarEst), ...
            1e-12);

        %% 7.13 SUBPORTADORAS DE DATOS

        demodDataSym = ...
            demodSym(ofdmInfo.DataIndices,:,:);

        chanEstData = ...
            chanEst(ofdmInfo.DataIndices,:,:);

        %% 7.14 ECUALIZACION

        [eqSym,csi] = wlanEHTEqualize( ...
            demodDataSym, ...
            chanEstData, ...
            nVarEst, ...
            cfgEHT, ...
            'EHT-Data');

        %% 7.15 RECUPERACION DEL PSDU

        rxPSDU = wlanEHTDataBitRecover( ...
            eqSym, ...
            nVarEst, ...
            csi, ...
            cfgEHT);

        rxPSDU = rxPSDU(:);

        %% 7.16 CALCULO DE BER

        nCompare = min( ...
            numel(txPSDU), ...
            numel(rxPSDU));

        bitErrors = sum( ...
            txPSDU(1:nCompare) ~= ...
            rxPSDU(1:nCompare));

        bitErrors = bitErrors + ...
            abs(numel(txPSDU)-numel(rxPSDU));

        totalBitErrors = ...
            totalBitErrors + bitErrors;

        totalComparedBits = ...
            totalComparedBits + numel(txPSDU);

        %% 7.17 CALCULO DE PER

        packetError = ...
            bitErrors > 0;

        numPacketErrors = ...
            numPacketErrors + packetError;

        if mod(numPackets,10)==0 || packetError

            fprintf(['Paquete %3d | offset=%3d | ' ...
                     'errores=%5d | acumulado PER=%d/%d\n'], ...
                numPackets, ...
                pktOffset, ...
                bitErrors, ...
                numPacketErrors, ...
                numPackets);

        end

    end

    %% 8. RESULTADOS POR SNR

    packetsTested(iSNR) = numPackets;

    packetsCorrect(iSNR) = ...
        numPackets - numPacketErrors;

    PER(iSNR) = ...
        numPacketErrors / numPackets;

    % BER sobre los PSDU recuperados
    if totalComparedBits > 0

        BER(iSNR) = ...
            totalBitErrors / totalComparedBits;

    else

        BER(iSNR) = NaN;

    end

    % Throughput util
    throughput(iSNR) = ...
        (double(numUsefulBits) * packetsCorrect(iSNR)) / ...
        (double(numPackets) * ppduDuration);

    spectralEfficiency(iSNR) = ...
        throughput(iSNR) / bwHz;

    fprintf('\n');
    fprintf('RESULTADO SNR %.1f dB\n',snrDB);
    fprintf('Paquetes enviados      : %d\n',numPackets);
    fprintf('Paquetes correctos     : %d\n',packetsCorrect(iSNR));
    fprintf('Paquetes con error     : %d\n',numPacketErrors);
    fprintf('PER                    : %.4f\n',PER(iSNR));

    if isnan(BER(iSNR))
        fprintf('BER                    : no disponible\n');
    else
        fprintf('BER                    : %.6e\n',BER(iSNR));
    end

    fprintf('Throughput util        : %.2f Mbps\n', ...
        throughput(iSNR)/1e6);

    fprintf('Eficiencia espectral   : %.3f bits/s/Hz\n', ...
        spectralEfficiency(iSNR));

end

%% 9. PORCENTAJE DEL THROUGHPUT IDEAL

throughputPercentIdeal = ...
    100 * throughput / idealThroughput;

%% 10. TABLA DE RESULTADOS

Resultados = table( ...
    snrRange(:), ...
    packetsTested(:), ...
    packetsCorrect(:), ...
    PER(:), ...
    BER(:), ...
    throughput(:)/1e6, ...
    throughputPercentIdeal(:), ...
    spectralEfficiency(:), ...
    'VariableNames',{ ...
    'SNR_dB', ...
    'Paquetes', ...
    'Correctos', ...
    'PER', ...
    'BER', ...
    'Throughput_Mbps', ...
    'Porcentaje_Ideal', ...
    'Eficiencia_bits_s_Hz'});

fprintf('\n');
fprintf('============================================================\n');
fprintf(' RESULTADOS FINALES\n');
fprintf('============================================================\n');

disp(Resultados);

fprintf('Referencia ideal:\n');
fprintf('  PER ideal             = 0\n');
fprintf('  BER ideal             = 0\n');
fprintf('  Throughput util ideal = %.2f Mbps\n', ...
    idealThroughput/1e6);

fprintf('  Eficiencia ideal      = %.3f bits/s/Hz\n', ...
    idealSpectralEfficiency);

%% 11. CARPETA DE FIGURAS

figDir = 'figuras_validacion';

if ~exist(figDir,'dir')
    mkdir(figDir);
end

%% 12. PER vs SNR

figure('Name','PER vs SNR','Color','w');

semilogy( ...
    snrRange, ...
    max(PER,1e-3), ...
    '-o', ...
    'LineWidth',1.5);

grid on;

xlabel('SNR (dB)');
ylabel('PER');

title( ...
    'Wi-Fi 7 - PER vs SNR - TGax Model-D, 11 m, MCS 10');

saveas(gcf, ...
    fullfile(figDir,'PER_vs_SNR.png'));

%% 13. BER vs SNR

figure('Name','BER vs SNR','Color','w');

berPlot = BER;

% Ajuste para escala logaritmica
berPlot(isnan(berPlot)) = 1;
berPlot = max(berPlot,1e-7);

semilogy( ...
    snrRange, ...
    berPlot, ...
    '-o', ...
    'LineWidth',1.5);

grid on;

xlabel('SNR (dB)');
ylabel('BER');

title( ...
    'Wi-Fi 7 - BER vs SNR - TGax Model-D, 11 m, MCS 10');

saveas(gcf, ...
    fullfile(figDir,'BER_vs_SNR.png'));

%% 14. THROUGHPUT vs SNR

figure('Name','Throughput vs SNR','Color','w');

plot( ...
    snrRange, ...
    throughput/1e6, ...
    '-o', ...
    'LineWidth',1.5);

hold on;

yline( ...
    idealThroughput/1e6, ...
    '--', ...
    'Referencia ideal');

grid on;

xlabel('SNR (dB)');
ylabel('Throughput util (Mbps)');

title( ...
    'Wi-Fi 7 - Throughput vs SNR - TGax Model-D, 11 m');

legend( ...
    'Model-D simulado', ...
    'Enlace ideal', ...
    'Location','southeast');

saveas(gcf, ...
    fullfile(figDir,'Throughput_vs_SNR.png'));

%% 15. EFICIENCIA ESPECTRAL

figure('Name','Eficiencia espectral','Color','w');

plot( ...
    snrRange, ...
    spectralEfficiency, ...
    '-o', ...
    'LineWidth',1.5);

hold on;

yline( ...
    idealSpectralEfficiency, ...
    '--', ...
    'Referencia ideal');

grid on;

xlabel('SNR (dB)');
ylabel('Eficiencia espectral (bits/s/Hz)');

title( ...
    'Wi-Fi 7 - Eficiencia espectral vs SNR');

legend( ...
    'Model-D simulado', ...
    'Enlace ideal', ...
    'Location','southeast');

saveas(gcf, ...
    fullfile(figDir,'Eficiencia_espectral_vs_SNR.png'));

%% 16. GUARDAR RESULTADOS

save( ...
    'resultados_validacion_final.mat', ...
    'snrRange', ...
    'PER', ...
    'BER', ...
    'throughput', ...
    'spectralEfficiency', ...
    'packetsTested', ...
    'packetsCorrect', ...
    'idealThroughput', ...
    'idealSpectralEfficiency', ...
    'Resultados', ...
    'chanInfo');

writetable( ...
    Resultados, ...
    'resultados_validacion_final.csv');

fprintf('\n');
fprintf('============================================================\n');
fprintf(' VALIDACION TERMINADA\n');
fprintf('============================================================\n');

fprintf('Archivo MAT : resultados_validacion_final.mat\n');
fprintf('Archivo CSV : resultados_validacion_final.csv\n');
fprintf('Figuras     : %s\n',figDir);

fprintf('\n');
fprintf('Validacion completada.\n');
fprintf('============================================================\n');