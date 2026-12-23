import Foundation

/// Everyday English words for drills. Drills pick the words that use only the keys learned so far.
public enum WordBank {
    public static let english: [String] = {
        var seen = Set<String>()
        return raw
            .split(whereSeparator: { $0 == " " || $0 == "\n" })
            .map(String.init)
            .filter { seen.insert($0).inserted }
    }()

    private static let raw = """
    a as ask asks add adds all alas fall falls flask flasks lad lads sad salad salads dad dads fad fads lass \
    sass alfalfa flak

    a ad ads aid aids sail sails said side sides slide slides idea ideas lake lakes like likes life file files \
    fail fails dial dials kid kids skid skied desk desks seed seeds feed feeds deal deals heal heals fake safe \
    else eel eels fee fees keel feel feels fiddle jade jail ill kill kills skill skills sell sells sea seas lead \
    leaf deaf dead deed field fields shield shelf self

    red rare read reads ride rides rule rules sure user users fur dark rude ruler rural drift drafts fire fired \
    rise risk dear dress raise rail rails rear rider fresh frail urge sure surf fuel fuels lure ruse sour

    the that this then they there their these those than thing things think thinks thought though through \
    the they this tide tie ties tight light night right sight fight eight height high hit hits gift gifts gate \
    gates great green grey guest guide guess huge hug hugs hut huts tag tags tar heat hate head heads hear heard \
    yard yards yet yes year years yell yellow eye eyes day days say says stay stays tray try trial style daily \
    shy sky dry fry key keys rays

    of off often old older open other our out over own work works word words world would write wrote \
    how who what where when while white which wide wise wish wait walk walks wall wealth weather went were wet \
    two too tool tools food foot four for from fork forest door doors floor flow flower follow good gold hold \
    hello hole holiday home hope hour house how load look looks lot low row sorrow sow slow show snow \
    story stories store stood stool soft solo world worth wood wool word swift sweet sword towel tower water

    can call called car card care case cat cause cell chair chance change check choice circle city class \
    clear clock close cloud cold color come comes cook cool copy cost could count course cover create cross \
    cup cut face fact rice race mice nice place pace space voice juice since dance

    make many map mark market match matter may me mean meet member men might mile milk mind miss model \
    moment money month more morning most mother move much music must my name near need never new news next \
    nice night no north note nothing now number

    back bad bag ball band bank base bath be bear beat became because become bed been before began begin \
    behind being believe below best better between big bird bit black blue board boat body book born both \
    bottom box boy brain bread break bring brother brown build built busy but buy by even every ever evening \
    vast view village visit voice vote valley value van very give gave given have live love move over

    quick quiet quite question queen equal square quality quarter quote quest extra example exact exit next \
    text box fix mix six tax wax fox relax expert explain express lazy zero zone size prize puzzle dozen \
    freeze breeze

    about above across act after again against age ago air almost alone along already also always among \
    and animal another answer any anything appear apple area arm army around arrive art ask at away baby \
    early earth easy eat edge egg end enough enter even fall family far farm fast father fear few find fine \
    finish first fish five fly follow form free friend front full game garden gas get girl glad glass go \
    going gone ground group grow had hair half hand happen happy hard has hat help her here hill him his \
    history hot hundred hunt idea if important in inside into is island it its job join jump just keep kind \
    king knew know land language large last late later laugh lay learn least leave left leg less let letter \
    level lie list listen little long lost made main man many may meal measure meet melt middle minute \
    moon mountain mouth much near neck need nose not now ocean office oil on once one only or order outside \
    page paint pair paper park part party pass past path pay people perhaps person pick picture piece plan \
    plant play please point poor possible power press pretty print problem pull push put rain ran reach ready \
    real reason record remember rest rich river road rock room round run sand sat save school science score \
    season seat second see seem seen send sense sentence serve set settle seven shape share sharp she ship \
    shoe short should shout side sign silver simple sing sister sit six sleep small smell smile so some son \
    song soon sound south speak special speed spell spend spring stand star start state step still stone \
    stop straight street strong student study such sudden summer sun supply surprise table tail take talk \
    tall teach team tell ten test thank them thick thin third three time to today together told tomorrow \
    took top total touch toward town train travel tree trip true turn type under unit until up upon us use \
    usual wait want warm was wash watch wave way we wear week weight well west wild will win wind window \
    winter with without woman wonder yard you young your
    """
}
