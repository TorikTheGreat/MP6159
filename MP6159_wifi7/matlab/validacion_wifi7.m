% =========================================================================
% VALIDACION DEL ENLACE Wi-Fi 7 / IEEE 802.11be
% =========================================================================
% Calcula PER, BER, throughput util y eficiencia espectral para los puntos
% de SNR definidos en project_config.m.
% =========================================================================

clear;
close all;
clc;

fprintf('============================================================\n');
fprintf(' VALIDACION Wi-Fi 7 / IEEE 802.11be\n');
fprintf('============================================================\n');

%% 1. Configuracion comun
p = project_config();
cfgEHT = tx_config(p);

fs = wlanSampleRate(cfgEHT);
ofdmInfo = wlanEHTOFDMInfo('EHT-Data', cfgEHT);

psduBytes = double(psduLength(cfgEHT));
numPSDUBits = psduBytes * 8;

apepBytes = double(cfgEHT.User{1}.APEPLength);
numUsefulBits = apepBytes * 8;

%% 2. Canal: crear UNA vez y resetear por paquete
[chan, chanInfo] = channel_config(p, cfgEHT);

%% 3. Referencia ideal de throughput
txTemplateBits = zeros(numPSDUBits,1);
txTemplate = wlanWaveformGenerator(txTemplateBits, cfgEHT);

ppduDuration = double(size(txTemplate,1)) / double(fs);

idealThroughput = double(numUsefulBits) / ppduDuration;

bwMHz = str2double(regexp( ...
    cfgEHT.ChannelBandwidth, '\d+', 'match', 'once'));
bwHz = bwMHz * 1e6;

idealSpectralEfficiency = idealThroughput / bwHz;

fprintf('Ancho de banda          : %s\n', cfgEHT.ChannelBandwidth);
fprintf('MCS                     : %d\n', cfgEHT.User{1}.MCS);
fprintf('Antenas Tx              : %d\n', cfgEHT.NumTransmitAntennas);
fprintf('Antenas Rx              : %d\n', p.numRxAntennas);
fprintf('Streams espaciales      : %d\n', ...
    cfgEHT.User{1}.NumSpaceTimeStreams);
fprintf('APEPLength              : %d bytes\n', apepBytes);
fprintf('PSDU real               : %d bytes\n', psduBytes);
fprintf('Guard Interval          : %.1f us\n', cfgEHT.GuardInterval);
fprintf('Canal                   : %s\n', p.delayProfile);
fprintf('Distancia               : %.1f m\n', p.txRxDistance);
fprintf('SNR evaluados           : ');
fprintf('%.1f ', p.snrRange);
fprintf('dB\n');
fprintf('Max. errores por SNR    : %d\n', p.maxNumErrors);
fprintf('Max. paquetes por SNR   : %d\n', p.maxNumPackets);
fprintf('Duracion PPDU           : %.2f us\n', ppduDuration*1e6);
fprintf('Throughput ideal        : %.2f Mbps\n', idealThroughput/1e6);
fprintf('Eficiencia ideal        : %.3f bits/s/Hz\n', ...
    idealSpectralEfficiency);

%% 4. Arreglos de resultados
snrRange = p.snrRange;
numSNR = numel(snrRange);

PER = zeros(1,numSNR);
BER = nan(1,numSNR);
throughput = zeros(1,numSNR);
spectralEfficiency = zeros(1,numSNR);
packetsTested = zeros(1,numSNR);
packetsCorrect = zeros(1,numSNR);
packetsRecovered = zeros(1,numSNR);
receiverFailures = zeros(1,numSNR);

%% 5. Semilla estadistica
rng(p.validationRngSeed, 'twister');

%% 6. Barrido
for iSNR = 1:numSNR

    snrDB = snrRange(iSNR);

    fprintf('\n');
    fprintf('============================================================\n');
    fprintf(' SNR = %.1f dB\n', snrDB);
    fprintf('============================================================\n');

    numPacketErrors = 0;
    numPackets = 0;
    numRecovered = 0;
    numRxFailures = 0;

    totalBitErrors = 0;
    totalComparedBits = 0;

    % Limitar el numero de mensajes de fallo que se imprimen.
    failuresPrinted = 0;

    while numPackets < p.maxNumPackets && ...
          numPacketErrors < p.maxNumErrors

        numPackets = numPackets + 1;

        r = simular_paquete( ...
            chan, p, cfgEHT, snrDB);

        if r.packetError
            numPacketErrors = numPacketErrors + 1;
        end

        if r.recovered
            numRecovered = numRecovered + 1;
            totalBitErrors = totalBitErrors + r.bitErrors;
            totalComparedBits = totalComparedBits + r.comparedBits;
        else
            numRxFailures = numRxFailures + 1;

            if failuresPrinted < 3
                fprintf('Paquete %3d: no recuperado', numPackets);
                if ~isempty(r.failureIdentifier)
                    fprintf(' [%s]', r.failureIdentifier);
                end
                fprintf('\n');
                failuresPrinted = failuresPrinted + 1;
            end
        end

        if mod(numPackets,10)==0 || r.packetError
            if r.recovered
                fprintf(['Paquete %3d | errores=%5d | ' ...
                         'acumulado PER=%d/%d\n'], ...
                    numPackets, r.bitErrors, ...
                    numPacketErrors, numPackets);
            end
        end
    end

    %% Resultados por SNR
    packetsTested(iSNR) = numPackets;
    packetsCorrect(iSNR) = numPackets - numPacketErrors;
    packetsRecovered(iSNR) = numRecovered;
    receiverFailures(iSNR) = numRxFailures;

    PER(iSNR) = numPacketErrors / numPackets;

    % BER calculada sobre las PSDU que fueron recuperadas.
    if totalComparedBits > 0
        BER(iSNR) = totalBitErrors / totalComparedBits;
    else
        BER(iSNR) = NaN;
    end

    throughput(iSNR) = ...
        (double(numUsefulBits) * packetsCorrect(iSNR)) / ...
        (double(numPackets) * ppduDuration);

    spectralEfficiency(iSNR) = throughput(iSNR) / bwHz;

    fprintf('\n');
    fprintf('RESULTADO SNR %.1f dB\n', snrDB);
    fprintf('Paquetes enviados      : %d\n', numPackets);
    fprintf('Paquetes recuperados   : %d\n', numRecovered);
    fprintf('Paquetes correctos     : %d\n', packetsCorrect(iSNR));
    fprintf('Paquetes con error     : %d\n', numPacketErrors);
    fprintf('Fallos del receptor    : %d\n', numRxFailures);
    fprintf('PER                    : %.4f\n', PER(iSNR));

    if isnan(BER(iSNR))
        fprintf('BER                    : no disponible\n');
    else
        fprintf('BER                    : %.6e\n', BER(iSNR));
    end

    fprintf('Throughput util        : %.2f Mbps\n', ...
        throughput(iSNR)/1e6);
    fprintf('Eficiencia espectral   : %.3f bits/s/Hz\n', ...
        spectralEfficiency(iSNR));
end

%% 7. Tabla
throughputPercentIdeal = 100 * throughput / idealThroughput;

Resultados = table( ...
    snrRange(:), ...
    packetsTested(:), ...
    packetsRecovered(:), ...
    packetsCorrect(:), ...
    receiverFailures(:), ...
    PER(:), ...
    BER(:), ...
    throughput(:)/1e6, ...
    throughputPercentIdeal(:), ...
    spectralEfficiency(:), ...
    'VariableNames',{ ...
    'SNR_dB', ...
    'Paquetes', ...
    'Recuperados', ...
    'Correctos', ...
    'Fallos_Receptor', ...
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
fprintf('  Throughput util ideal = %.2f Mbps\n', idealThroughput/1e6);
fprintf('  Eficiencia ideal      = %.3f bits/s/Hz\n', ...
    idealSpectralEfficiency);

%% 8. Figuras
figDir = 'figuras_validacion';

if ~exist(figDir,'dir')
    mkdir(figDir);
end

% PER
figure('Name','PER vs SNR','Color','w');
semilogy(snrRange, max(PER,1e-3), '-o', 'LineWidth',1.5);
grid on;
xlabel('SNR (dB)');
ylabel('PER');
title('Wi-Fi 7 - PER vs SNR - TGax Model-D, 11 m, MCS 10');
saveas(gcf, fullfile(figDir,'PER_vs_SNR.png'));

% BER
figure('Name','BER vs SNR','Color','w');
berPlot = BER;
berPlot(isnan(berPlot)) = 1;
berPlot = max(berPlot,1e-7);
semilogy(snrRange, berPlot, '-o', 'LineWidth',1.5);
grid on;
xlabel('SNR (dB)');
ylabel('BER');
title('Wi-Fi 7 - BER vs SNR - TGax Model-D, 11 m, MCS 10');
saveas(gcf, fullfile(figDir,'BER_vs_SNR.png'));

% Throughput
figure('Name','Throughput vs SNR','Color','w');
plot(snrRange, throughput/1e6, '-o', 'LineWidth',1.5);
hold on;
yline(idealThroughput/1e6, '--', 'Referencia ideal');
grid on;
xlabel('SNR (dB)');
ylabel('Throughput util (Mbps)');
title('Wi-Fi 7 - Throughput vs SNR - TGax Model-D, 11 m');
legend('Model-D','Enlace ideal','Location','southeast');
saveas(gcf, fullfile(figDir,'Throughput_vs_SNR.png'));

% Eficiencia espectral
figure('Name','Eficiencia espectral','Color','w');
plot(snrRange, spectralEfficiency, '-o', 'LineWidth',1.5);
hold on;
yline(idealSpectralEfficiency, '--', 'Referencia ideal');
grid on;
xlabel('SNR (dB)');
ylabel('Eficiencia espectral (bits/s/Hz)');
title('Wi-Fi 7 - Eficiencia espectral vs SNR');
legend('Model-D','Enlace ideal','Location','southeast');
saveas(gcf, fullfile(figDir,'Eficiencia_espectral_vs_SNR.png'));

%% 9. Guardar resultados
resultDir = 'resultados';
if ~exist(resultDir,'dir')
    mkdir(resultDir);
end

save( ...
    fullfile(resultDir,'resultados_validacion.mat'), ...
    'snrRange', ...
    'PER', ...
    'BER', ...
    'throughput', ...
    'spectralEfficiency', ...
    'packetsTested', ...
    'packetsRecovered', ...
    'packetsCorrect', ...
    'receiverFailures', ...
    'idealThroughput', ...
    'idealSpectralEfficiency', ...
    'Resultados', ...
    'chanInfo', ...
    'p');

writetable(Resultados, fullfile(resultDir,'resultados_validacion.csv'));

fprintf('\n');
fprintf('============================================================\n');
fprintf(' VALIDACION TERMINADA\n');
fprintf('============================================================\n');
fprintf('Archivo MAT : resultados/resultados_validacion.mat\n');
fprintf('Archivo CSV : resultados/resultados_validacion.csv\n');
fprintf('Figuras     : %s\n', figDir);

fprintf('============================================================\n');
