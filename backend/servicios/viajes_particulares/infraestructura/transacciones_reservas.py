"""Confirma cupos y reservas antes de entregar los eventos a Redis."""

from contextlib import asynccontextmanager

from compartido.infraestructura.persistencia import BaseDatosPostgres, uuid_o_nulo


class EventosDiferidos:
    def __init__(self, destino):
        self.destino = destino
        self.eventos = []

    async def publicar_evento_ruta(self, ruta_id, evento):
        self.eventos.append((self.destino.publicar_evento_ruta, ruta_id, evento))

    async def publicar_evento_usuario(self, usuario_id, evento):
        self.eventos.append((self.destino.publicar_evento_usuario, usuario_id, evento))

    async def publicar(self):
        for publicar, destinatario, evento in self.eventos:
            await publicar(destinatario, evento)


@asynccontextmanager
async def confirmar_reserva(contenedor, *, reserva_id=None, ruta_id=None):
    base = contenedor.base_datos
    notificaciones = contenedor.notificaciones
    if not isinstance(base, BaseDatosPostgres):
        yield notificaciones
        return

    diferidas = EventosDiferidos(notificaciones)
    async with base.transaccion() as conexion:
        # Todos los flujos adquieren primero el bloqueo de la ruta, luego el de la reserva.
        if reserva_id is not None:
            await conexion.fetchval(
                "SELECT id FROM rutas_particulares WHERE id = "
                "(SELECT ruta_id FROM reservas_particulares WHERE id=$1) FOR UPDATE",
                uuid_o_nulo(reserva_id),
            )
        elif ruta_id is not None:
            await conexion.fetchval(
                "SELECT id FROM rutas_particulares WHERE id=$1 FOR UPDATE",
                uuid_o_nulo(ruta_id),
            )
        yield diferidas
    await diferidas.publicar()
