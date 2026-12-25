import UserNotifications

@MainActor
enum Avisos {
    private static var centro: UNUserNotificationCenter { .current() }
    private static let salud = "salud"

    static func pedirPermiso() async {
        _ = try? await centro.requestAuthorization(options: [.alert, .sound])
    }

    static func sinDecidir() async -> Bool {
        await centro.notificationSettings().authorizationStatus == .notDetermined
    }

    static func reprogramar(_ avisos: [Aviso]) {
        let ids = (0..<8).map { "inicio-\($0)" } + ["fin", "caduca"]
        centro.removePendingNotificationRequests(withIdentifiers: ids)
        for aviso in avisos {
            anadir(aviso.id, aviso.titulo, aviso.texto, en: aviso.fecha.timeIntervalSinceNow)
        }
    }

    /// Queda programado al terminar la noche y se sustituye si Salud confirma a tiempo.
    static func esperarSalud(_ noche: Noche) {
        anadir(salud, "\(Formato.duracion(noche.duracion)) en cama",
               "No se ha podido guardar en Salud. Se reintentará solo.", en: 120)
    }

    static func guardadoEnSalud(_ noche: Noche) async {
        // Solo si se esperaba esta mañana: los reintentos de noches pasadas no avisan.
        guard await centro.pendingNotificationRequests().contains(where: { $0.identifier == salud }) else { return }
        anadir(salud, "\(Formato.duracion(noche.duracion)) en cama", "Guardado en Salud.", en: 1)
    }

    static func olvidarSalud() {
        centro.removePendingNotificationRequests(withIdentifiers: [salud])
    }

    private static func anadir(_ id: String, _ titulo: String, _ texto: String, en segundos: TimeInterval) {
        let contenido = UNMutableNotificationContent()
        contenido.title = titulo
        contenido.body = texto
        let cuando = UNTimeIntervalNotificationTrigger(timeInterval: max(1, segundos), repeats: false)
        centro.add(UNNotificationRequest(identifier: id, content: contenido, trigger: cuando))
    }
}
