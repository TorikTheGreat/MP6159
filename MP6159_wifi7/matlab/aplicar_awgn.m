function [rx_ruidosa, info_ruido] = aplicar_awgn(rx_canal, snrDB, cfgEHT)
%APLICAR_AWGN Agrega ruido blanco gaussiano al enlace Wi-Fi.
%   El SNR por subportadora se convierte a la referencia utilizada por awgn()
%   considerando la FFT y el numero de subportadoras activas.

if ~isscalar(snrDB) || ~isfinite(snrDB)
    error('WiFi7:AWGN:SNR', 'snrDB debe ser un escalar finito.');
end

if any(~isfinite(rx_canal(:)))
    error('WiFi7:AWGN:EntradaNoFinita', ...
        'La salida del canal contiene NaN o Inf.');
end

ofdmInfo = wlanEHTOFDMInfo('EHT-Data', cfgEHT);

snrValue = convertSNR( ...
    snrDB, ...
    'snrsc', ...
    'snr', ...
    'FFTLength', ofdmInfo.FFTLength, ...
    'NumActiveSubcarriers', ofdmInfo.NumTones);

rx_ruidosa = awgn(rx_canal, snrValue);

if any(~isfinite(rx_ruidosa(:)))
    error('WiFi7:AWGN:SalidaNoFinita', ...
        'La senal despues de AWGN contiene NaN o Inf.');
end

info_ruido = struct();
info_ruido.snrSubcarrier_dB = snrDB;
info_ruido.snrAwgn_dB = snrValue;
info_ruido.fftLength = ofdmInfo.FFTLength;
info_ruido.numActiveSubcarriers = ofdmInfo.NumTones;
info_ruido.powerBefore = mean(abs(rx_canal(:)).^2);
info_ruido.powerAfter = mean(abs(rx_ruidosa(:)).^2);
end
