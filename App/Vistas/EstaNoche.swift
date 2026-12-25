import SwiftUI

struct EstaNoche: View {
    let fase: Fase
    @Environment(\.paleta) private var c
    @Environment(\.ahora) private var ahora
    @Environment(Registro.self) private var registro
    @Environment(Navegacion.self) private var nav

    private var e: Estado { registro.estado }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch fase {
            case .espera: espera
            case .durmiendo: durmiendo
            case .pausa: pausa
            case .hecha: hecha
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: Antes de dormir

    @ViewBuilder private var espera: some View {
        if !e.configurada {
            Titulo("Falta un paso")
            Entradilla("Para que Manta empiece y termine sola, conecta el Enfoque Sueño en la app Atajos. Solo se hace una vez.")
            Button("Configurar los atajos") { nav.hoja = .atajos }.buttonStyle(Boton()).padding(.top, 18)
            Spacer(minLength: 20)
            pieManual("¿Quieres probar ya?")
        } else if e.faltaInicio(ahora) {
            Titulo("El registro no ha empezado")
            Entradilla("Son más de las \(Formato.hora(minutos: e.ajustes.acostarse)) y no ha llegado la señal de Sueño.")
            Recuadro(titulo: e.ajustes.estimar ? "Puedes dejarlo así" : "Empieza tú",
                     texto: e.ajustes.estimar
                        ? "Por la mañana calcularé el inicio con los movimientos del iPhone. Si lo prefieres exacto, empieza ahora."
                        : "La estimación está apagada, así que esta noche solo quedará registrada si empiezas ahora.") {
                Button("Me voy a dormir") { Task { await registro.meVoyADormir() } }
            }
        } else {
            Titulo("Listo para esta noche")
            Entradilla("Empieza solo cuando se active el Enfoque Sueño, normalmente a las \(Text(Formato.hora(minutos: e.ajustes.acostarse)).font(.texto(16, .fuerte)).foregroundStyle(c.tinta)).")
            Spacer(minLength: 20)
            if let ultima = e.noches.max(by: { $0.fin < $1.fin }) {
                Button { nav.hoja = .noche(ultima.id) } label: {
                    HStack {
                        Text(nombre(ultima))
                        Spacer()
                        Text(Formato.duracion(ultima.duracion)).monospacedDigit()
                    }
                    .font(.texto(16, .fuerte))
                    .padding(.horizontal, 20).frame(minHeight: 50)
                    .background(c.hoja, in: .capsule).contentShape(.capsule)
                }
                .buttonStyle(.plain)
            }
            pieManual("¿No ha empezado solo?")
        }
    }

    private func pieManual(_ pregunta: String) -> some View {
        HStack(spacing: 6) {
            Text(pregunta).font(.texto(14)).foregroundStyle(c.pieDeManta)
            Button("Me voy a dormir") { Task { await registro.meVoyADormir() } }.buttonStyle(Enlazado())
        }
        .frame(maxWidth: .infinity).padding(.top, 8)
    }

    private func nombre(_ n: Noche) -> String {
        let cal = Calendar.current
        let clave = cal.claveNoche(n.inicio)
        let dias = cal.dateComponents([.day], from: clave, to: cal.startOfDay(for: ahora)).day
        return dias == 1 ? "Anoche" : Formato.diaCorto(clave).capitalized(with: Formato.locale)
    }

    // MARK: Durante la noche

    @ViewBuilder private var durmiendo: some View {
        if let s = e.sesion {
            Text("En cama desde las \(Text(Formato.hora(s.inicio)).font(.texto(16, .fuerte)))")
            Contador(tiempo: s.contado(hasta: ahora)).padding(.top, 6).padding(.bottom, 10)
            if e.faltaFin(ahora) {
                Recuadro(titulo: "¿Ya estás en pie?", texto: registro.levanteEstimado.map {
                    "No ha llegado el fin de Sueño. El iPhone se movió a las \(Formato.hora($0))."
                } ?? "No ha llegado el fin de Sueño.") {
                    Button(registro.levanteEstimado.map { "Desperté a las \(Formato.hora($0))" } ?? "Desperté") { desperte() }
                }
            } else {
                Entradilla("Termina solo cuando se desactive Sueño.")
            }
            Spacer(minLength: 20)
            HStack(spacing: 10) {
                Button("Pausar") { Task { await registro.pausar() } }
                Button("Parar") { nav.hoja = .parar }
            }
            .buttonStyle(Boton())
            if !e.faltaFin(ahora) {
                HStack(spacing: 6) {
                    Text("¿No termina solo?").font(.texto(14)).foregroundStyle(c.suave)
                    Button("Desperté") { desperte() }.buttonStyle(Enlazado())
                }
                .frame(maxWidth: .infinity).padding(.top, 6)
            }
        }
    }

    @ViewBuilder private var pausa: some View {
        if let s = e.sesion, let desde = s.pausadaDesde {
            Text("En pausa desde las \(Text(Formato.hora(desde)).font(.texto(16, .fuerte)))")
            Contador(tiempo: s.contado(hasta: ahora)).padding(.top, 6).padding(.bottom, 10)
            Entradilla("Este rato no cuenta. Si se desactiva Sueño, la noche acaba en la pausa.")
            Spacer(minLength: 20)
            HStack(spacing: 10) {
                Button("Reanudar") { Task { await registro.reanudar() } }
                Button("Parar") { nav.hoja = .parar }
            }
            .buttonStyle(Boton())
        }
    }

    private func desperte() {
        Task { if await registro.desperte() == nil { nav.decir("Duró menos de 10 minutos y no se ha guardado") } }
    }

    // MARK: Por la mañana

    @ViewBuilder private var hecha: some View {
        if let n = e.nocheReciente(ahora) {
            Text("En cama").font(.titular(22, .title2)).accessibilityAddTraits(.isHeader)
            Contador(tiempo: n.duracion).padding(.top, 6).padding(.bottom, 10)
            Tira(noche: n).padding(.top, 20)
            Datos(noche: n) { Salud.guardar(nav) }.padding(.top, 8)
            Button("Corregir horas") { nav.hoja = .corregir(n.id) }.buttonStyle(Boton()).padding(.top, 12)
        }
    }
}

struct Titulo: View {
    let texto: String
    init(_ texto: String) { self.texto = texto }
    var body: some View {
        Text(texto).font(.titular(34)).tracking(-0.6).fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

struct Entradilla: View {
    let texto: LocalizedStringKey
    @Environment(\.paleta) private var c
    init(_ texto: LocalizedStringKey) { self.texto = texto }
    var body: some View {
        Text(texto).foregroundStyle(c.suave).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 300, alignment: .leading).padding(.top, 10)
    }
}

struct Recuadro<Accion: View>: View {
    let titulo: String
    let texto: String
    @ViewBuilder var accion: Accion
    @Environment(\.paleta) private var c

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titulo).font(.texto(16, .fuerte))
            Text(texto).font(.texto(15)).fixedSize(horizontal: false, vertical: true).padding(.bottom, 10)
            accion.buttonStyle(Boton(tipo: .aviso))
        }
        .padding(18)
        .foregroundStyle(c.sobre)
        .background(c.acento, in: .rect(cornerRadius: 24))
        .padding(.top, 18)
    }
}
