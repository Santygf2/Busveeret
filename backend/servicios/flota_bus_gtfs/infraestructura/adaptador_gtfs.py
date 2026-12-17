"""Adaptador de proyección a estándares GTFS estático y GTFS-Realtime (`VehiclePositions`)."""

from datetime import UTC, datetime
from typing import Any

from servicios.flota_bus_gtfs.dominio.entidades import RutaBus, ViajeBusActivo
from servicios.flota_bus_gtfs.dominio.puertos import PuertoExportadorGTFS


class AdaptadorExportadorGTFS(PuertoExportadorGTFS):
    """Genera estructuras interoperables GTFS estático y GTFS-Realtime."""

    def generar_gtfs_estatico(
        self,
        rutas: list[RutaBus],
        nombres_empresas: dict[str, str],
    ) -> dict[str, Any]:
        agencies = [
            {
                "agency_id": empresa_id,
                "agency_name": nombre,
                "agency_timezone": "America/Bogota",
                "agency_lang": "es",
            }
            for empresa_id, nombre in nombres_empresas.items()
        ]
        gtfs_routes: list[dict[str, Any]] = []
        gtfs_stops: list[dict[str, Any]] = []
        gtfs_shapes: list[dict[str, Any]] = []

        for ruta in rutas:
            gtfs_routes.append(
                {
                    "route_id": ruta.id,
                    "agency_id": ruta.empresa_id,
                    "route_short_name": ruta.nombre,
                    "route_long_name": f"{ruta.origen} - {ruta.destino}",
                    "route_type": 3,  # 3 = Bus según estándar GTFS
                    "tarifa_cop": ruta.tarifa_cop,
                    "usa_paradas": ruta.usa_paradas,
                }
            )
            for parada in ruta.paradas_vigentes():
                gtfs_stops.append(
                    {
                        "stop_id": parada.id,
                        "route_id": ruta.id,
                        "stop_name": parada.nombre,
                        "stop_lat": parada.latitud,
                        "stop_lon": parada.longitud,
                        "stop_sequence": parada.orden,
                    }
                )
            for seq, coord in enumerate(ruta.geometria_vigente().get("coordinates", []), start=1):
                gtfs_shapes.append(
                    {
                        "shape_id": f"shape_{ruta.id}",
                        "shape_pt_lon": float(coord[0]),
                        "shape_pt_lat": float(coord[1]),
                        "shape_pt_sequence": seq,
                    }
                )

        return {
            "agency": agencies,
            "routes": gtfs_routes,
            "stops": gtfs_stops,
            "shapes": gtfs_shapes,
        }

    def serializar_posicion_vehiculo_gtfs_rt(self, viaje: ViajeBusActivo) -> dict[str, Any]:
        return {
            "id": viaje.id,
            "vehicle": {
                "trip": {
                    "trip_id": viaje.id,
                    "route_id": viaje.ruta_id,
                },
                "vehicle": {
                    "id": viaje.conductor_id,
                    "label": f"bus-{viaje.conductor_id[:8]}",
                },
                "position": {
                    "latitude": viaje.latitud,
                    "longitude": viaje.longitud,
                    "bearing": viaje.rumbo_grados,
                    "speed": round(viaje.velocidad_kmh / 3.6, 2),  # m/s estándar GTFS-RT
                },
                "timestamp": int(viaje.ultima_actualizacion.timestamp()),
            },
        }

    def generar_gtfs_realtime_vehiculos(
        self,
        viajes_activos: list[ViajeBusActivo],
    ) -> dict[str, Any]:
        return {
            "header": {
                "gtfs_realtime_version": "2.0",
                "incrementality": "FULL_DATASET",
                "timestamp": int(datetime.now(UTC).timestamp()),
            },
            "entity": [self.serializar_posicion_vehiculo_gtfs_rt(v) for v in viajes_activos],
        }
