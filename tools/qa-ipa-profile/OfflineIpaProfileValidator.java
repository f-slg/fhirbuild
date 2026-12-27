import java.io.InputStream;
import java.io.OutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Set;
import java.util.TreeSet;
import org.hl7.fhir.validation.ValidationEngine;
import org.hl7.fhir.utilities.http.ManagedWebAccess;
import org.hl7.fhir.utilities.FhirPublication;
import org.hl7.fhir.model.core.OperationOutcome;
import org.hl7.fhir.model.core.formats.JsonParser;
import org.hl7.fhir.model.utilities.formats.FhirFormat;

/** Official Validator API, exact package versioned profile, no custom rules. */
public class OfflineIpaProfileValidator {
  public static void main(String[] args) throws Exception {
    if(args.length!=3)throw new IllegalArgumentException("fixtures, outcomes, tx cache");
    Path fixtures=Path.of(args[0]), results=Path.of(args[1]),txcache=Path.of(args[2]);
    ManagedWebAccess.setAccessPolicy(ManagedWebAccess.WebAccessPolicy.PROHIBITED);
    ValidationEngine engine=new ValidationEngine.ValidationEngineBuilder()
      .withVersion("4.0.1").withNoTerminologyServer()
      .withTerminologyCachePath(txcache.toString())
      .withThoVersion("6.2.0").withExtensionsVersion("5.4.1")
      .fromSource("hl7.fhir.r4.core#4.0.1");
    String tx=engine.setTerminologyServer(null,null,FhirPublication.R4,(String)null);
    System.out.println("TERMINOLOGY_SETUP "+tx);
    ManagedWebAccess.setAccessPolicy(ManagedWebAccess.WebAccessPolicy.PROHIBITED);
    // Exact cached package ID, including declared pinned dependencies.
    engine.getIgLoader().loadIg(engine.getIgs(),engine.getBinaries(),"hl7.fhir.uv.ipa#1.0.0",false);
    engine.prepare();
    Set<String> expected=Set.of("hl7.fhir.r4.core#4.0.1",
      "hl7.fhir.xver-extensions#0.1.0","hl7.terminology.r4#6.2.0",
      "hl7.terminology.r4#7.5.0","hl7.fhir.uv.extensions.r4#5.4.1",
      "hl7.fhir.uv.ipa#1.0.0","hl7.fhir.uv.smart-app-launch#2.0.0","hl7.terminology.r4#5.0.0");
    Set<String> loaded=new TreeSet<>(engine.getContext().getLoadedPackages());
    System.out.println("ENGINE_FHIR_VERSION "+engine.getContext().getFHIRVersion());
    System.out.println("ENGINE_PACKAGES "+loaded);
    if(!"4.0.1".equals(engine.getContext().getFHIRVersion())||!loaded.equals(expected))
      throw new IllegalStateException("wrong exact cached IG closure");
    for(String name:new String[]{"BaseMissingIdentifier","ProfilePositive","ProfileMissingIdentifier"}){
      OperationOutcome outcome;
      try(InputStream stream=Files.newInputStream(fixtures.resolve(name+".json"))){
        // Declared versioned Patient.meta.profile is the profile selector.
        // No global profile is imposed on the base control.
        outcome=engine.validate(FhirFormat.JSON,stream,List.of());
      }
      try(OutputStream out=Files.newOutputStream(results.resolve(name+".outcome.json"))){
        new JsonParser(engine.getContext().getModelContext()).compose(out,outcome);
      }
      System.out.println("OUTCOME "+name);
    }
    if(!new TreeSet<>(engine.getContext().getLoadedPackages()).equals(expected))
      throw new IllegalStateException("package resolution changed during validation");
  }
}
