import SwiftUI
import UIKit

struct HojaVista: View {
    let hoja: Hoja
    @Environment(\.paleta) private var c
    @Environment(\.ahora) private var ahora
    @Environment(Registro.self) private var registro
    @Environment(Navegacion.self) private var nav
    @State private var alto: CGFloat = 320

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(titulo).font(.titular(26, .title)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Cerrar") { nav.hoja = nil }.font(.texto(16, .fuerte)).frame(minHeight: 44).buttonStyle(.plain)
                }
                .padding(.bottom, 8)
                contenido
            }
            .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 16)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { alto = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .font(.texto())
        .foregroundStyle(c.tinta)
        .tint(c.tinta)
        .presentationDetents([.height(alto)])
        .presentationCornerRadius(32)
        .presentationBackground(c.hoja)
    }

    private func noche(_ id: UUID) -> Noche? { registro.estado.noches.first { $0.id == id } }

    private var titulo: String {
        switch hoja {
        case .parar: "¿Parar el registro?"
        case .noche(let id): noche(id).map { Formato.noche(Calendar.current.claveNoche($0.inicio)) } ?? "Noche"
        case .corregir: "Corregir horas"
        case .anadir: "Añadir noche"
        case .atajos: "Configurar los atajos"
        }
    }

    @ViewBuilder private var contenido: some View {
        switch hoja {
        case .parar: parar
        case .noche(let id): if let n = noche(id) { detalle(n) }
        case .corregir(let id): if let n = noche(id) { Horas(clave: Calendar.current.claveNoche(n.inicio), noche: n) }
        case .anadir(let clave): Horas(clave: clave, noche: nil)
        case .atajos: Guia()
        }
    }

    @ViewBuilder private var parar: some View {
        if let s = registro.estado.sesion {
            let contado = s.contado(hasta: ahora)
            Text("Llevas \(Formato.duracion(contado)) en cama. Si lo paras, no volverá a empezar hasta la próxima noche.")
                .fixedSize(horizontal: false, vertical: true)
            if contado >= Noche.minima {
                Button("Parar y guardar") {
                    nav.hoja = nil
                    Task { await registro.parar() }
                }
                .buttonStyle(Boton()).padding(.top, 14)
            }
            Button("Descartar esta noche") {
                nav.hoja = nil
                Task { await nav.conDeshacer("Noche descartada", registro) { await registro.descartar() } }
            }
            .buttonStyle(Boton(tipo: .tranquilo)).padding(.top, 10)
        }
    }

    @ViewBuilder private func detalle(_ n: Noche) -> some View {
        Contador(tiempo: n.duracion, tamano: 54)
        Tira(noche: n).padding(.top, 16)
        Datos(noche: n) { nav.hoja = nil; Salud.guardar(nav) }.padding(.top, 8)
        Button("Corregir horas") { nav.hoja = .corregir(n.id) }.buttonStyle(Boton()).padding(.top, 10)
        Button("Borrar noche") {
            nav.hoja = nil
            Task { await nav.conDeshacer(n.guardados.isEmpty ? "Noche borrada" : "Borrada de Manta, no de Salud", registro) { registro.borrar(n.id) } }
        }
        .buttonStyle(Boton(tipo: .tranquilo)).padding(.top, 10)
    }
}

private struct Horas: View {
    let clave: Date
    let noche: Noche?
    @State private var acoste: Int
    @State private var levante: Int
    @State private var tocado = false
    @Environment(\.paleta) private var c
    @Environment(\.ahora) private var ahora
    @Environment(Registro.self) private var registro
    @Environment(Navegacion.self) private var nav

    init(clave: Date, noche: Noche?) {
        self.clave = clave
        self.noche = noche
        let a = Registro.compartido.estado.ajustes
        _acoste = State(initialValue: noche.map { Calendar.current.minutos($0.inicio) } ?? a.acostarse)
        _levante = State(initialValue: noche.map { Calendar.current.minutos($0.fin) } ?? a.levantarse)
    }

    var body: some View {
        let intervalo = Calendar.current.intervalo(clave: clave, acoste: acoste, levante: levante, ahora: ahora)
        VStack(alignment: .leading, spacing: 0) {
            Text(Formato.noche(clave))
            HStack(alignment: .top, spacing: 12) {
                campo("Me acosté", $acoste)
                campo("Me levanté", $levante)
            }
            .padding(.vertical, 14)
            Text(intervalo.map { Formato.duracion(contado($0)) + " en cama" }
                 ?? "Revisa las horas: la noche debe haber terminado y durar entre 10 minutos y 16 horas.")
                .font(.texto(16, .fuerte)).fixedSize(horizontal: false, vertical: true)
            if let noche, !noche.guardados.isEmpty {
                Text("Salud ya tiene las horas anteriores. Se añadirá una muestra nueva; borra la antigua desde la app Salud para no contarla dos veces.")
                    .font(.texto(14)).foregroundStyle(c.suave).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            }
            Button("Guardar horas") {
                guard let intervalo else { return }
                nav.hoja = nil
                Task {
                    await nav.conDeshacer("Horas guardadas", registro) {
                        if let noche { registro.corregir(noche.id, intervalo) } else { registro.anadir(intervalo) }
                    }
                }
            }
            .buttonStyle(Boton()).disabled(intervalo == nil || (noche != nil && !tocado)).padding(.top, 14)
        }
        .onChange(of: [acoste, levante]) { tocado = true }
    }

    /// Lo que contará la noche con esas horas, ya sin las pausas.
    private func contado(_ intervalo: DateInterval) -> TimeInterval {
        guard var copia = noche else { return intervalo.duration }
        if tocado { copia.corregir(inicio: intervalo.start, fin: intervalo.end) }
        return copia.duracion
    }

    private func campo(_ t: String, _ m: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(t).font(.texto(16, .semi))
            SelectorHora(titulo: t, minutos: m)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct Guia: View {
    @Environment(\.paleta) private var c
    @Environment(Registro.self) private var registro
    @State private var faltanPermisos = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Solo se hace una vez: un atajo y dos automatizaciones.").fixedSize(horizontal: false, vertical: true)

            if faltanPermisos {
                Button("Permitir movimiento y avisos") {
                    Task {
                        await Movimiento.pedirPermiso()
                        await Avisos.pedirPermiso()
                        await registro.sincronizar()
                        await comprobar()
                    }
                }
                .buttonStyle(Boton()).padding(.top, 14)
            }

            apartado("1. El atajo «\(Salud.atajo)»", [
                "En Atajos, crea un atajo y llámalo exactamente \(Salud.atajo).",
                "Añade «Tramos para Salud», de Manta.",
                "Añade «Repetir con todos los elementos» sobre ese resultado.",
                "Dentro, añade «Registrar muestra de salud»: tipo Sueño, valor «En cama», y como fechas el Inicio y el Fin de Repetir elemento.",
                "Debajo, también dentro, añade «Confirmar guardado en Salud», de Manta, con Repetir elemento.",
                "Para guardar también los ratos despierto: al final del atajo, fuera de la repetición, repite los pasos 2 a 5 con «Despertares para Salud» y el valor «Despierto».",
            ])
            apartado("2. Al acostarte", [
                "En Automatización, crea una de Enfoque y elige Sueño.",
                "Marca «Al activar» y «Ejecutar inmediatamente».",
                "Añade «Empezar registro», de Manta.",
                "Añade «Ejecutar atajo» y elige \(Salud.atajo). Recupera lo que quedara pendiente.",
            ])
            apartado("3. Al levantarte", [
                "Crea otra igual con «Al desactivar» y «Ejecutar inmediatamente».",
                "Añade «Terminar registro», de Manta.",
                "Añade «Ejecutar atajo» y elige \(Salud.atajo).",
            ])
            Text("Si no aparece Sueño dentro de Enfoque, usa la automatización «Sueño» con «Comienza la hora de dormir» y «Al despertar». Si dejas «Ejecutar tras confirmar», tendrás que tocar un aviso cada noche.")
                .font(.texto(14)).foregroundStyle(c.suave).fixedSize(horizontal: false, vertical: true).padding(.top, 12)
            Text("Para probarlo, activa Sueño, espera más de diez minutos y desactívalo. La primera vez, acepta los permisos que pida iOS.")
                .font(.texto(14)).foregroundStyle(c.suave).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            Button("Abrir Atajos") { UIApplication.shared.open(URL(string: "shortcuts://")!) }
                .buttonStyle(Boton(tipo: faltanPermisos ? .tranquilo : .principal)).padding(.top, 14)
        }
        .task { await comprobar() }
    }

    private func comprobar() async {
        let avisos = await Avisos.sinDecidir()
        faltanPermisos = Movimiento.sinDecidir || avisos
    }

    private func apartado(_ titulo: String, _ pasos: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(titulo).font(.titular(18, .title3)).accessibilityAddTraits(.isHeader)
            ForEach(Array(pasos.enumerated()), id: \.offset) { i, paso in
                HStack(alignment: .firstTextBaseline, spacing: 11) {
                    Text("\(i + 1)").font(.texto(14, .fuerte)).foregroundStyle(c.sobre)
                        .frame(width: 23, height: 23).background(c.acento, in: .circle)
                    Text(paso).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.top, 20)
    }
}
