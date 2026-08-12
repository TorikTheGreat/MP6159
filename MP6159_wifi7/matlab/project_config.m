function p = project_config()
%PROJECT_CONFIG Parametros comunes de la simulacion Wi-Fi 7.
%   Centraliza la configuracion del transmisor, canal y validacion.

% Capa fisica
p.chanBW          = 'CBW80';
p.numTxAntennas   = 4;
p.numRxAntennas   = 2;
p.numSTS          = 2;
p.spatialMapping  = 'Fourier';
p.mcs             = 10;
p.apepLength      = 2000;      % bytes
p.guardInterval   = 0.8;       % microsegundos
p.ehtLTFType      = 4;

% Canal WLAN TGax
p.delayProfile       = 'Model-D';
p.txRxDistance       = 11;        % m
p.carrierFrequency   = 5.29e9;    % Hz
p.environmentalSpeed = 0.089;     % km/h
p.largeScaleFading   = 'None';
p.fluorescentEffect  = false;

% Simulacion
p.rngSeed            = 2026;
p.validationRngSeed  = 99;
p.snrRange           = 35:2.5:45; % dB
p.testSNRdB          = 45;        % dB
p.maxNumErrors       = 20;
p.maxNumPackets      = 100;
p.prePadSamples      = 20;
p.postPadSamples     = 50;
end
