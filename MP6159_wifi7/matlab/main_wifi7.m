% =========================================================================
% SIMULACION DE ENLACE Wi-Fi 7 / IEEE 802.11be
% =========================================================================
% Ejecuta un paquete completo:
% configuracion -> transmisor -> canal TGax -> AWGN -> receptor -> BER
% =========================================================================

clear;
close all;
clc;

fprintf('============================================================\n');
fprintf(' SIMULACION Wi-Fi 7 / IEEE 802.11be\n');
fprintf('============================================================\n');

p = project_config();
cfgEHT = tx_config(p);
rng(p.rngSeed,'twister');

[tx_waveform, tx_psdu, info_tx] = transmisor_wifi7(p, cfgEHT);

[rx_canal, chanInfo, info_canal] = canal_wifi7( ...
    tx_waveform, p, cfgEHT);

[rx_ruidosa, info_ruido] = aplicar_awgn( ...
    rx_canal, p.testSNRdB, cfgEHT);

rx_sync = receptor_sincronizacion(rx_ruidosa, cfgEHT);
[rx_psdu, info_rx] = receptor_datos(rx_sync, cfgEHT);

nCompare = min(numel(tx_psdu),numel(rx_psdu));
bitErrors = sum(tx_psdu(1:nCompare) ~= rx_psdu(1:nCompare));
bitErrors = bitErrors + abs(numel(tx_psdu)-numel(rx_psdu));
ber = bitErrors / numel(tx_psdu);
packetError = bitErrors > 0;

fprintf('Ancho de banda        : %s\n', cfgEHT.ChannelBandwidth);
fprintf('MCS                   : %d\n', cfgEHT.User{1}.MCS);
fprintf('Antenas Tx / Rx       : %d / %d\n', ...
    cfgEHT.NumTransmitAntennas, p.numRxAntennas);
fprintf('Streams espaciales    : %d\n', ...
    cfgEHT.User{1}.NumSpaceTimeStreams);
fprintf('Guard Interval        : %.1f us\n', cfgEHT.GuardInterval);
fprintf('PSDU                  : %d bytes\n', numel(tx_psdu)/8);
fprintf('Canal                 : %s\n', p.delayProfile);
fprintf('Distancia             : %.1f m\n', p.txRxDistance);
fprintf('Retardo maximo        : %.1f ns\n', chanInfo.maxDelay_ns);
fprintf('RMS delay spread      : %.1f ns\n', chanInfo.rmsDelaySpread_ns);
fprintf('SNR                   : %.1f dB\n', p.testSNRdB);
fprintf('Offset PPDU           : %d muestras\n', rx_sync.packetOffset);
fprintf('CFO total estimado    : %.3f Hz\n', rx_sync.totalCFO_Hz);
fprintf('Bits recuperados      : %d\n', numel(rx_psdu));
fprintf('Errores de bit        : %d\n', bitErrors);
fprintf('BER                   : %.6g\n', ber);
fprintf('Error de paquete      : %d\n', packetError);

if packetError == 0
    fprintf('\nRESULTADO: paquete recuperado sin errores.\n');
else
    fprintf('\nRESULTADO: paquete recuperado con errores.\n');
end

fprintf('\nPara el barrido estadistico ejecute: validacion_wifi7\n');
