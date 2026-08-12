function cfgEHT = tx_config(p)
%TX_CONFIG Construye la configuracion IEEE 802.11be EHT.

cfgEHT = wlanEHTMUConfig(p.chanBW);

cfgEHT.NumTransmitAntennas = p.numTxAntennas;
cfgEHT.User{1}.NumSpaceTimeStreams = p.numSTS;
cfgEHT.RU{1}.SpatialMapping = p.spatialMapping;
cfgEHT.User{1}.MCS = p.mcs;
cfgEHT.User{1}.APEPLength = p.apepLength;
cfgEHT.GuardInterval = p.guardInterval;
cfgEHT.EHTLTFType = p.ehtLTFType;
end
