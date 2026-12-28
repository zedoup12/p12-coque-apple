import AVFoundation
import ExpoModulesCore

public class P12WebModule: Module {
  public func definition() -> ModuleDefinition {
    Name("P12Web")

    View(P12WebView.self) {
      Events("onEvenement")
      Prop("reglage") { (view: P12WebView, reglage: Reglage) in view.appliquer(reglage) }
      AsyncFunction("executer") { (view: P12WebView, js: String, promise: Promise) in
        guard let m = view.moteur else { return promise.reject("P12_ABSENT", "Aucun moteur web") }
        m.executer(js) { resultat, erreur in
          if let erreur { promise.reject("P12_JS", erreur) } else { promise.resolve(resultat ?? "") }
        }
      }.runOnQueue(.main)
      AsyncFunction("recharger") { (view: P12WebView) in
        view.recharger()
      }.runOnQueue(.main)
      AsyncFunction("capturer") { (view: P12WebView, largeur: Double, promise: Promise) in
        guard let m = view.moteur else { return promise.reject("P12_ABSENT", "Aucun moteur web") }
        m.capturer(CGFloat(largeur)) { image in promise.resolve(image ?? "") }
      }.runOnQueue(.main)
    }
  }
}

struct Reglage: Record {
  @Field var adresse: String = ""
  @Field var script: String = ""
  @Field var agent: String = ""
  @Field var moteur: String = "" // vide : le meilleur disponible
}

class P12WebView: ExpoView {
  let onEvenement = EventDispatcher()
  var moteur: P12Moteur?
  private var adresse = ""

  func appliquer(_ r: Reglage) {
    guard !r.adresse.isEmpty, r.adresse != adresse, let url = URL(string: r.adresse) else { return }
    adresse = r.adresse
    if moteur == nil {
      try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
      let m = P12Moteur(avecScript: r.script, agent: r.agent, force: r.moteur)
      m.surEvenement = { [weak self] type, donnees in self?.onEvenement(["type": type, "donnees": donnees]) }
      if let v = m.vue {
        v.frame = bounds
        v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(v)
      }
      moteur = m
      let nom = m.nom
      DispatchQueue.main.async { [weak self] in self?.onEvenement(["type": "moteur", "donnees": nom]) }
    }
    moteur?.charger(url)
  }

  func recharger() {
    moteur?.recharger()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    moteur?.vue?.frame = bounds
  }

  deinit {
    let m = moteur
    DispatchQueue.main.async { m?.arreter() }
  }
}
