function [chan, chanInfo] = channel_config(p, cfgEHT)
%CHANNEL_CONFIG Configura el canal WLAN TGax Model-D.
%   Escenario interior NLOS de 11 m a 5.29 GHz.
%
%   Referencias:
%   IEEE 802.11-03/940r4, TGn Channel Models.
%   IEEE 802.11-14/0882r4, IEEE 802.11ax Channel Model Document.
%   IEEE 802.11-19/0719r1, TGbe Channel Model Document.

if ~isequal(cfgEHT.ChannelBandwidth, p.chanBW)
    error('channel_config:anchoDeBandaInconsistente', ...
        ['El ancho de banda del transmisor (%s) no coincide con p.chanBW (%s).'], ...
        cfgEHT.ChannelBandwidth, p.chanBW);
end

chan = wlanTGaxChannel;
chan.DelayProfile            = p.delayProfile;
chan.NumTransmitAntennas     = cfgEHT.NumTransmitAntennas;
chan.NumReceiveAntennas      = p.numRxAntennas;
chan.ChannelBandwidth        = cfgEHT.ChannelBandwidth;
chan.SampleRate              = wlanSampleRate(cfgEHT);
chan.TransmitReceiveDistance = p.txRxDistance;
chan.LargeScaleFadingEffect  = p.largeScaleFading;
chan.CarrierFrequency        = p.carrierFrequency;
chan.EnvironmentalSpeed      = p.environmentalSpeed;

% FluorescentEffect aplica unicamente a los perfiles Model-D y Model-E.
if any(strcmpi(p.delayProfile, {'Model-D','Model-E'}))
    chan.FluorescentEffect = p.fluorescentEffect;
end

% El flujo aleatorio global permite obtener una nueva realizacion al
% ejecutar reset(chan) antes de cada paquete.
ci = info(chan);

chanInfo = ci;
chanInfo.maxDelay_ns       = ci.PathDelays(end)*1e9;
chanInfo.rmsDelaySpread_ns = localRMSDelaySpread(ci);
chanInfo.guardInterval_ns  = cfgEHT.GuardInterval*1000;
chanInfo.breakpoint_m      = localBreakpoint(p.delayProfile);
chanInfo.sinISI            = chanInfo.maxDelay_ns < chanInfo.guardInterval_ns;
chanInfo.esNLOS            = p.txRxDistance >= chanInfo.breakpoint_m;

if chanInfo.sinISI
    veredictoISI = sprintf('retardo max %.0f ns < GI %.0f ns: sin ISI', ...
        chanInfo.maxDelay_ns, chanInfo.guardInterval_ns);
else
    veredictoISI = sprintf('retardo max %.0f ns >= GI %.0f ns: HAY ISI', ...
        chanInfo.maxDelay_ns, chanInfo.guardInterval_ns);

    warning('channel_config:excedeGI', ...
        ['El retardo maximo del canal (%.0f ns) alcanza o supera el ' ...
         'intervalo de guarda (%.0f ns).'], ...
        chanInfo.maxDelay_ns, chanInfo.guardInterval_ns);
end

if chanInfo.esNLOS
    veredictoLOS = sprintf('%g m >= breakpoint %g m => NLOS', ...
        p.txRxDistance, chanInfo.breakpoint_m);
else
    veredictoLOS = sprintf('%g m < breakpoint %g m => LOS', ...
        p.txRxDistance, chanInfo.breakpoint_m);
end

chanInfo.justificacion = sprintf('%s a %g m (%s). %s. %s', ...
    p.delayProfile, p.txRxDistance, veredictoLOS, veredictoISI, ...
    'IEEE 802.11-03/940r4, 802.11-14/0882r4, 802.11-19/0719r1.');
end

function ds = localRMSDelaySpread(ci)
%LOCALRMSDELAYSPREAD Calcula el RMS delay spread a partir de info(chan).
g = 10.^(ci.AveragePathGains(:).'/10);
g = g/sum(g);
tau = ci.PathDelays(:).';
ds = sqrt(sum(g.*tau.^2) - (sum(g.*tau))^2)*1e9;
end

function dbp = localBreakpoint(perfil)
%LOCALBREAKPOINT Distancia de breakpoint por perfil, en metros.
switch upper(perfil)
    case {'MODEL-A','MODEL-B','MODEL-C'}
        dbp = 5;
    case 'MODEL-D'
        dbp = 10;
    case 'MODEL-E'
        dbp = 20;
    case 'MODEL-F'
        dbp = 30;
    otherwise
        error('channel_config:perfilDesconocido', ...
            'Perfil de retardo no reconocido: %s', perfil);
end
end
