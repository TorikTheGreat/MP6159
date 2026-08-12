# Simulación Wi-Fi 7 / IEEE 802.11be

Proyecto de simulación de un enlace Wi-Fi 7 en MATLAB R2025b con WLAN Toolbox.

El modelo implementa la cadena completa:

`Transmisor EHT -> canal TGax Model-D -> AWGN -> receptor -> métricas`

## Configuración

- IEEE 802.11be / EHT
- ancho de banda: CBW80
- MCS: 10
- antenas Tx: 4
- antenas Rx: 2
- spatial streams: 2
- spatial mapping: Fourier
- APEPLength: 2000 bytes
- Guard Interval: 0.8 µs
- EHT-LTF Type: 4
- canal: TGax Model-D
- distancia: 11 m
- frecuencia portadora: 5.29 GHz

## Archivos

- `project_config.m`: parámetros comunes.
- `tx_config.m`: configuración EHT.
- `transmisor_wifi7.m`: generación de la PPDU.
- `channel_config.m`: configuración del canal TGax.
- `canal_wifi7.m`: paso de la PPDU por el canal.
- `aplicar_awgn.m`: adición de ruido.
- `receptor_sincronizacion.m`: detección, CFO y sincronización.
- `receptor_datos.m`: estimación de canal, ecualización y recuperación PSDU.
- `simular_paquete.m`: simulación de un paquete.
- `main_wifi7.m`: demostración de extremo a extremo.
- `validacion_wifi7.m`: barrido de SNR y generación de métricas.

## Ejecución

En MATLAB, seleccione la carpeta `matlab` como directorio actual.

Para ejecutar un paquete a 45 dB:

```matlab
main_wifi7
```

Para ejecutar la validación estadística:

```matlab
validacion_wifi7
```

La validación genera:

- `resultados/resultados_validacion.csv`
- `resultados/resultados_validacion.mat`
- `figuras_validacion/PER_vs_SNR.png`
- `figuras_validacion/BER_vs_SNR.png`
- `figuras_validacion/Throughput_vs_SNR.png`
- `figuras_validacion/Eficiencia_espectral_vs_SNR.png`

## Métricas

La validación reporta:

- Packet Error Rate (PER)
- Bit Error Rate (BER)
- throughput útil
- eficiencia espectral

## Modelo de canal

Se utiliza `wlanTGaxChannel` con perfil `Model-D`. Los parámetros del escenario
están centralizados en `project_config.m`.

Referencias del modelo de canal:

- IEEE 802.11-03/940r4, *TGn Channel Models*.
- IEEE 802.11-14/0882r4, *IEEE 802.11ax Channel Model Document*.
- IEEE 802.11-19/0719r1, *TGbe Channel Model Document*.
