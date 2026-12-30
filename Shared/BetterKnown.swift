// Written by scripts/better-known.py, from Wikidata (CC0). Don't edit it: run that instead.
import Foundation

/// Which of several titles of a name is clearly the best known, by its pages on the Wikipedias, as the servers don't say: of a
/// film and a show at least 3 times over, so that Siri doesn't ask between Friends and a film of 1912, and of films alone
/// 1.5 times, for Aladdin of 1992, and of shows alone 2 times, for The Office of 2005.
enum BetterKnown {
    static func isShow(_ said: String) -> Bool { shows.contains(FilmSeries.key(said)) }
    static func isFilm(_ said: String) -> Bool { films.contains(FilmSeries.key(said)) }

    /// The year of the film.
    static func year(of said: String) -> Int? { years[FilmSeries.key(said)] }
    /// The year of the show.
    static func showYear(of said: String) -> Int? { showYears[FilmSeries.key(said)] }

    private static func names(_ list: String) -> Set<String> { Set(list.split(separator: "\n").map { FilmSeries.key(String($0)) }) }

    private static let shows = names("""
    24
    all in the family
    bates motel
    berlin
    billions
    blacklist
    bones
    boys
    castle
    chosen
    chuck
    clarence
    dark
    doctor who
    echo
    euphoria
    firefly
    forever
    friends
    good doctor
    happy days
    heirs
    heroes
    house of cards
    i claudius
    joey
    kim possible
    knight rider
    la linea
    law and order
    lucifer
    marco polo
    monk
    neighbours
    office
    once upon a time
    prisoner
    roswell
    shameless
    supernatural
    walking dead
    wheel of time
    x files
    """)

    private static let films = names("""
    10 things i hate about you
    20 000 leagues under the sea
    a christmas carol
    a place in the sun
    about time
    abyss
    accused
    ace ventura pet detective
    adventures of robin hood
    aladdin
    alice in wonderland
    all about eve
    alvin and the chipmunks
    amadeus
    amazing spider man
    american gigolo
    around the world in 80 days
    astro boy
    avengers
    bad guys
    bad teacher
    batman and robin
    beast
    beauty and the beast
    beethoven
    ben hur
    black narcissus
    black panther
    blonde
    braindead
    brave
    breathless
    bus stop
    cape fear
    chronicle
    cinderella
    cinderella man
    circle
    civil war
    cleopatra
    clueless
    collateral
    collector
    conqueror
    crash
    cube
    dangerous liaisons
    das boot
    dead ringers
    decameron
    devil
    devils
    diary of anne frank
    doctor zhivago
    doubt
    drive
    eagle
    eclipse
    elle
    elvis
    exorcist
    family
    fantastic four
    fatal attraction
    first wives club
    flash gordon
    four weddings and a funeral
    free willy
    fury
    game
    generals daughter
    ghost in the shell
    ghostbusters
    ghosted
    giant
    godzilla
    gold rush
    green hornet
    guardians of the galaxy
    hand of god
    haunting
    hercules
    hero
    hitchhikers guide to the galaxy
    hostage
    how the west was won
    howards end
    hugo
    i am legend
    i am sam
    i know what you did last summer
    i spy
    identity
    idiot
    immortals
    in the heat of the night
    incredible hulk
    inside man
    insider
    interview with the vampire
    iron man
    island
    jack and jill
    jumanji
    jungle book
    king arthur
    labyrinth
    land before time
    last tycoon
    leopard
    les miserables
    life is beautiful
    little mermaid
    lol
    lone ranger
    love story
    lover
    man on fire
    man who fell to earth
    manhattan
    marie antoinette
    mask
    melancholia
    mercy
    minority report
    moby dick
    monsters vs aliens
    mosquito coast
    mother
    mr and mrs smith
    mummy
    muppets
    my fair lady
    my little pony equestria girls
    naked city
    name of the rose
    napoleon
    neighbors
    net
    neverending story
    next
    nine
    no mans land
    notorious
    odyssey
    oliver twist
    one
    one fine day
    paddington
    persona
    peter pan
    peter rabbit
    picnic at hanging rock
    pinocchio
    planet of the apes
    player
    police story
    quo vadis
    rabbit hole
    rainmaker
    ransom
    red balloon
    revenant
    richie rich
    robin hood
    robocop
    rocketeer
    roommate
    rosemarys baby
    rush
    rush hour
    scent of a woman
    sense and sensibility
    shazam
    shining
    snatch
    spiral
    split
    stalker
    street fighter
    stuart little
    superman
    suspicion
    taken
    tarzan
    taxi driver
    thirteen
    time bandits
    tinker tailor soldier spy
    titanic
    tourist
    training day
    tremors
    true lies
    untouchables
    van helsing
    vanity fair
    wanted
    war of the worlds
    way we were
    weird science
    wings
    witch
    witness for the prosecution
    yearling
    zootopia
    """)

    private static func dated(_ list: String) -> [String: Int] {
        var years: [String: Int] = [:]
        for line in list.split(separator: "\n") { years[FilmSeries.key(String(line.dropLast(5)))] = Int(line.suffix(4)) }
        return years
    }

    private static let showYears = dated("""
    alfred hitchcock presents 1955
    animaniacs 1993
    avatar the last airbender 2005
    ben 10 2005
    blacklist 2013
    charlies angels 1976
    charmed 1998
    cowboy bebop 1998
    criminal minds 2005
    dallas 1978
    defenders 2017
    digimon adventure 1999
    doctors 2016
    empire 2015
    entourage 2004
    esmeralda 1997
    eureka 2006
    flash 2014
    forever 2014
    franklin 1997
    fugitive 1963
    future is wild 2002
    genius 2017
    ghosts 2021
    good wife 2009
    gossip girl 2007
    happy together 2006
    house of anubis 2011
    house of cards 2013
    icarly 2007
    inspector gadget 1983
    kung fu 1972
    la mujer de judas 2002
    la usurpadora 1998
    lassie 1954
    lie to me 2009
    life on mars 2006
    little house on the prairie 1974
    little women 2022
    marco polo 2014
    masterchef 1990
    melrose place 1992
    merlin 2008
    messiah 2020
    mickey mouse clubhouse 2006
    millennium 1996
    monster 2022
    moomin 1990
    mr and mrs smith 2024
    muchacha italiana viene a casarse 2014
    my sassy girl 2001
    numbers 2005
    office 2005
    once upon a time 2011
    parenthood 2010
    pokemon 1997
    powerpuff girls 1998
    pretty little liars 2010
    pride and prejudice 1995
    prisoner 1967
    quantum leap 1989
    rebelde 2004
    robin hood 2006
    ronja the robbers daughter 2014
    rubi 2004
    rugrats 1991
    scandal 2012
    second chance 2005
    shameless 2011
    sherlock holmes 1984
    shogun 2024
    skins 2007
    spider man 1994
    spy 2019
    suits 2011
    teen wolf 2011
    thorn birds 1983
    titans 2018
    top gear 2002
    transformers robots in disguise 2015
    twilight zone 1959
    twin peaks 1990
    ultraman 1966
    untouchables 1959
    v 2009
    watcher 2022
    what if 2021
    """)

    private static let years = dated("""
    11 11 11 2011
    12 angry men 1957
    13 2010
    13 assassins 2010
    13 minutes 2015
    1922 2017
    25th hour 2002
    3 10 to yuma 2007
    39 steps 1935
    47 ronin 2013
    a better tomorrow 1986
    a chinese ghost story 1987
    a christmas carol 2009
    a dogs life 1918
    a kiss before dying 1991
    a little princess 1995
    a man and a woman 1966
    a perfect day 2015
    a simple story 1978
    a single man 2009
    a soldiers story 1984
    a streetcar named desire 1951
    a study in scarlet 1933
    a wedding 1978
    a womans face 1941
    a womans life 2016
    abandoned 2006
    abigail 2024
    abominable 2019
    about last night 1986
    above the law 1988
    abyss 1989
    accountant 2016
    accused 1988
    across the pacific 1942
    action jackson 1988
    adams apples 2005
    adams rib 1949
    after death 1915
    after the wedding 2006
    age of innocence 1993
    air 2023
    akira 1988
    aladdin 1992
    aladdin and his magic lamp 1967
    alexander 2004
    alexander the great 1956
    algiers 1938
    alibi 1929
    alice 1990
    alive 1993
    all the brothers were valiant 1953
    all the kings men 1950
    alpha 2018
    always 1989
    amateur 2025
    amazing grace 2006
    amazing spider man 2012
    ambulance 2022
    amen 2002
    american beauty 1999
    amityville horror 2005
    amy 2015
    anaconda 1997
    anastasia 1997
    and god created woman 1956
    and soon the darkness 2010
    and then there were none 1945
    angel face 1953
    angels in the outfield 1994
    animal farm 1954
    animal kingdom 2010
    animals 2026
    anna 2019
    anna christie 1930
    antichrist 2009
    apartment 1960
    apex 2026
    apparition 2012
    apprentice 2024
    arabian nights 1974
    armageddon 1998
    armed and dangerous 1986
    army 1996
    arrival 2016
    arsene lupin 2004
    arthur 1981
    artists and models 1955
    assassin 2015
    assassins 1995
    assault 1986
    assistant 2019
    athena 2022
    attack 1956
    attention bandits 1951
    audition 1999
    ava 2020
    avatar 2009
    avengers 2012
    awake 2007
    babe 1995
    babes in toyland 1934
    babysitter 2017
    bachelor 1999
    bachelor party 1984
    bad boys 1995
    bad company 2002
    bad education 2004
    bad girl 1931
    ballad of narayama 1983
    bananas 1971
    bandits 2001
    bangkok dangerous 2008
    barabbas 1961
    barbara 2012
    barbarian 2022
    barsaat 1949
    battle of the sexes 2017
    beach 2000
    bear 1988
    beau geste 1939
    beautiful boy 2018
    beauty and the beast 1991
    bedazzled 2000
    beekeeper 2024
    before the fall 2004
    bel ami 2012
    believer 2001
    ben hur 1959
    benji 1974
    beowulf 2007
    bernie 2011
    beyond 1981
    beyond the clouds 1995
    bfg 2016
    big hit 1998
    big man 1908
    big night 1996
    big sleep 1946
    big trouble 2002
    bigamist 1953
    bird 1988
    birth of a nation 1915
    black box 2021
    black cat 1934
    black eagle 1988
    black knight 2001
    black rain 1989
    black sheep 2006
    black swan 2010
    black widow 2021
    blackbird 2019
    blackmail 1929
    blade 1998
    blind date 1987
    blind side 2009
    blood ties 2013
    blue angel 1930
    blue bird 1976
    blue lagoon 1980
    blue steel 1989
    body and soul 1947
    bodyguard 1992
    bolero 1984
    bombshell 2019
    boomerang 1992
    border 2018
    bordertown 2006
    born yesterday 1950
    boss 2016
    bounty hunter 2010
    bourne identity 2002
    box 2009
    boy 2016
    brain 1969
    bram stokers dracula 1992
    brave 2012
    brave one 2007
    braveheart 1995
    brazil 1985
    breadwinner 2017
    break up 2006
    breakthrough 2019
    breath 2007
    breathe 2017
    breathless 1960
    breed 2006
    brewsters millions 1985
    brick 2005
    bride 2026
    bridge 1959
    bros 2022
    brother 1997
    brute force 1947
    bug 2006
    bulldog drummond 1929
    bullet 1996
    bullet train 2022
    burn 1969
    cabin fever 2002
    cake 2014
    call 2013
    call of the wild 2020
    camille 1936
    canal 1956
    candy 2006
    captain 2017
    captain america 1990
    captain blood 1935
    casino royale 2006
    cat and the canary 1927
    cave 2005
    cell 2000
    center stage 2000
    centurion 2010
    chain reaction 1996
    challenge 2023
    champions 2018
    changeling 2008
    chaos 2005
    charlottes web 1973
    chasers 1994
    cheaper by the dozen 2003
    cheat 1915
    chef 2014
    chicago 2002
    chicken little 2005
    children of the corn 1984
    childs play 1988
    chocolat 2000
    christine 1983
    cimarron 1931
    cinderella 1950
    cinderella man 2005
    circus 1928
    clash of the titans 2010
    classic 2003
    cleaner 2007
    cleopatra 1963
    climax 2018
    cloak and dagger 1946
    close 2022
    closet 2001
    cobra 1986
    cocktail 1988
    cold war 2018
    collector 1965
    college 1927
    color purple 1985
    comedians 1967
    coming home 1978
    commando 1985
    companion 2013
    company 2002
    conclave 2024
    concussion 2015
    condemned 2007
    coney island 1917
    conqueror 1956
    conquest 1937
    conspiracy 2001
    contact 1997
    contraband 2012
    contract 2006
    control 2007
    cool world 1992
    coolie 1983
    count dracula 1970
    countdown 2019
    courier 2020
    cousins 1959
    cowboys 1972
    crash 2004
    creator 2023
    criminal 2016
    crisis 1946
    crow 1994
    crucible 1996
    crush 1993
    cube 1997
    cure 1917
    cursed 2005
    cut 2014
    d o a 1950
    daag 1973
    damage 1992
    damned 1969
    damsel 2024
    dangerous 1935
    dangerous liaisons 1988
    dangerous lies 2020
    danton 1983
    dark angel 1935
    dark city 1998
    dark places 2015
    dark star 1974
    darkest hour 2017
    david copperfield 1935
    dawns here are quiet 1972
    day after 1983
    days of glory 2006
    dead 1987
    dead souls 1909
    dear john 2010
    death sentence 2007
    debt 2010
    deep 1977
    deep blue sea 1999
    deep cover 1992
    deep end 1970
    deep water 2022
    deewaar 1975
    deja vu 2006
    deliver us from evil 2014
    deliverance 1972
    deluge 1974
    demonic 2021
    demons 1985
    dersu uzala 1975
    descent 2005
    desert flower 2009
    desire 1936
    destiny 1921
    detour 1945
    devdas 2002
    devi 1960
    devil 2010
    devil is a woman 1935
    devotion 2022
    diabolique 1954
    diary of a wimpy kid 2010
    diary of a wimpy kid rodrick rules 2011
    diary of anne frank 1959
    dick tracy 1990
    dictator 2012
    dilwale 2015
    dinner 2017
    dirty dancing 1987
    disraeli 1929
    divide 2011
    django 1966
    doctor zhivago 1965
    dogs of war 1980
    dolls 2002
    domino 2005
    don 2006
    don juan 1926
    don quixote 1957
    doom 2005
    door 2012
    dorian gray 2009
    dostana 2008
    dove 1927
    down to earth 2001
    dreams 1990
    dressed to kill 1980
    dresser 1983
    drive 2011
    driven 2001
    duck soup 1933
    duel 1971
    dumbo 1941
    dunkirk 2017
    eagle 2011
    earth 1930
    earth vs the spider 1958
    earthquake 1974
    east lynne 1931
    eden 2024
    edge 1997
    edge of darkness 2010
    edge of seventeen 2016
    el dorado 1966
    election 1999
    elvira madigan 1967
    elvis 2022
    embrace of the vampire 1995
    emmanuelle 1974
    employee of the month 2006
    end 2024
    end of the affair 1999
    end of the world 1916
    endless 2017
    enemy 2013
    enforcer 1976
    enigma 2001
    escape room 2019
    eternity 2025
    euphoria 2018
    eureka 1983
    everest 2015
    ex 2006
    exam 2009
    experiment 2010
    exposed 2016
    extinction 2018
    extraction 2020
    eye 2008
    eye for an eye 1996
    eye in the sky 2015
    eyewitness 1981
    ezra 2023
    face on the bar room floor 1914
    fahrenheit 451 1966
    fail safe 1964
    fair play 2023
    fallen 1998
    family 2013
    family business 1989
    fanny 1961
    farewell 2019
    fast and furious 2009
    fast and the furious 2001
    father 2020
    father sergius 1918
    faust 1926
    fear 1996
    fever pitch 2005
    fidelity 2000
    fighter 2010
    final cut 2004
    fire 1996
    fire and ice 1983
    fire down below 1997
    fire with fire 2012
    firm 1993
    fixer 1968
    flesh and blood 1985
    flight 2012
    flower of evil 2003
    fly 1986
    fly me to the moon 2024
    focus 2015
    footloose 1984
    foreigner 2017
    forever young 1992
    forgotten 2004
    foul play 1978
    four horsemen of the apocalypse 1921
    frankenweenie 2012
    frankie and johnny 1991
    freaks 1932
    freaky friday 2003
    freeheld 2015
    frenzy 1972
    fresh 2022
    front 1976
    frozen 2013
    fugitive 1993
    fun with dick and jane 2005
    funny people 2009
    fury 2014
    gallipoli 1981
    gambler 2014
    game of death 1978
    garden of allah 1936
    gaslight 1944
    general 1926
    genius 2016
    get out 2017
    ghajini 2008
    ghost 1990
    ghost ship 2002
    giant 1956
    gimme shelter 1970
    girl 2018
    girl next door 2004
    girl on the train 2016
    girl with the dragon tattoo 2011
    girls 1962
    gladiator 2000
    glass 2019
    glass castle 2017
    glory 1989
    go 1999
    goat 2026
    goddess 1934
    godzilla king of the monsters 2019
    going in style 2017
    going the distance 2010
    gold 2016
    goldfinger 1964
    golem 1915
    gone 2012
    gone in 60 seconds 2000
    goodbye mr chips 1939
    goodnight mommy 2014
    grand canyon 1991
    grandmaster 2013
    great gatsby 2013
    grudge 2004
    guard 2011
    guardian 2006
    guardians 2017
    gung ho 1986
    hail caesar 2016
    hail mary 1985
    hairspray 2007
    halloween 1978
    hamilton 2020
    hamlet 1948
    hand that rocks the cradle 1992
    hands of orlac 1924
    hannibal 2001
    happening 2008
    happy end 2017
    happy go lucky 2008
    happy new year 2014
    happy together 1997
    harakiri 1962
    hard boiled 1992
    hard to be a god 2013
    hawaii 1966
    head on 2004
    head over heels 2001
    headless horseman 1973
    heart of a dog 1988
    heat 1995
    heaven and earth 1993
    heiresses 2018
    helen of troy 1956
    hellraiser 1987
    help 2011
    hercules 1997
    hero 2002
    hidden 1987
    hidden agenda 1990
    hide and seek 2005
    high and low 1963
    high life 2018
    high society 1956
    highwaymen 2019
    hitman 2007
    hobbit 1977
    holes 2003
    holiday 2006
    holy mountain 1973
    home 2015
    home of the brave 2006
    hoodlum 1997
    hook 1991
    hope 2026
    hope springs 2012
    horsemen 2009
    hostel 2005
    hot pursuit 2015
    hours 2002
    house of the dead 2003
    house that jack built 2018
    housemaid 2025
    how to rob a bank 2026
    how to train your dragon 2010
    howl 2010
    humoresque 1946
    hunchback of notre dame 1996
    hunt 2012
    hunted 2003
    hurricane 1999
    hypnotic 2023
    i 2015
    i know what you did last summer 1997
    idiot 1951
    illusionist 2006
    im still here 2024
    immortal 2004
    immortals 2011
    importance of being earnest 2002
    impossible 2012
    impostor 2001
    in darkness 2011
    in laws 2003
    in old california 1910
    in the name of the father 1993
    in the shadow of the moon 2019
    indian summer 1972
    indian tomb 1959
    indiscreet 1958
    infamous 2006
    inferno 2016
    informer 1935
    inner circle 1991
    innocent 1976
    innocents 1961
    inside 2007
    inside out 2015
    insomnia 2002
    intermezzo 1939
    interview 2014
    into the sun 2005
    invasion 2007
    invasion of the body snatchers 1956
    invasion u s a 1985
    invincible 2006
    iron claw 2023
    iron man 2008
    island 2005
    island of lost souls 1932
    it 2017
    italian job 2003
    its alive 1974
    ivanhoe 1952
    jason and the argonauts 1963
    jazz singer 1927
    jesus 1980
    jigsaw 2017
    joan of arc 1948
    joker 2019
    jolly fellows 1934
    journey 1959
    joy 2015
    joy ride 2001
    judge 2014
    julia 1977
    julius caesar 1953
    jungle 2017
    just friends 2005
    khoobsurat 2014
    kicking and screaming 2005
    kid 1921
    kidnap 2016
    kikis delivery service 1989
    killer elite 2011
    king 2019
    king and i 1956
    king of comedy 1982
    kingdom 2007
    kiss of the spider woman 1985
    kitchen 2019
    kon tiki 2012
    la reine margot 1994
    labyrinth 1986
    lady 2011
    lady and the tramp 1955
    lady vanishes 1938
    lady windermeres fan 1925
    lamb 2021
    largent 1983
    lassie come home 1943
    last adventure 1967
    last command 1928
    last dance 1996
    last frontier 2020
    last house on the left 1972
    last laugh 1924
    last man on earth 1964
    last night 2010
    last of the mohicans 1992
    last supper 1995
    last tycoon 1976
    laura 1944
    lawless 2012
    leap year 2010
    les miserables 2012
    letter 1940
    leviathan 2014
    libertine 2004
    lie with me 2005
    life 2017
    life is beautiful 1997
    lighthouse 2019
    lights of new york 1928
    like crazy 2011
    like father like son 2013
    lilies of the field 1963
    lilo and stitch 2002
    lion 2015
    lion in winter 1968
    lion king 1994
    lionheart 1990
    lipstick 1976
    little fish 2005
    little mermaid 1989
    little monsters 2019
    little one 2018
    little prince 2015
    lol 2012
    lone ranger 2013
    lone star 1996
    long days journey into night 1962
    long walk 2025
    lord jim 1965
    losers 2010
    lost city 2022
    lost horizon 1937
    lost world 1925
    love aaj kal 2009
    love bug 1968
    love in the afternoon 1957
    love me tender 1956
    love on the run 1979
    love songs 2007
    love story 1970
    loveless 2017
    lover 1992
    lovers 1958
    loves of carmen 1948
    lower depths 1957
    luck 2022
    m 1931
    ma ma 2015
    mad love 2001
    madagascar 2005
    madchen in uniform 1931
    made in italy 2020
    maggie 2015
    magic flute 1975
    magician 1958
    magnificent obsession 1954
    magnificent seven 1960
    maid 2009
    maltese falcon 1941
    man from nowhere 2010
    man in the iron mask 1998
    man of the year 2006
    man on fire 2004
    man who knew too much 1956
    man who laughs 1928
    man who loved women 1977
    mandy 2018
    mansfield park 1999
    marie antoinette 2006
    martin eden 2019
    mask 1994
    master 2012
    mata hari 1931
    matilda 1996
    max 2015
    mayerling 1968
    mean girls 2004
    mechanic 2011
    medea 1969
    merchant of venice 2004
    mercy 2026
    message 1976
    messi 2014
    metropolis 1927
    mexican 2001
    michael 2026
    midnight 1939
    midway 2019
    milk 2008
    minotaur 2026
    miracle 2004
    miracle on 34th street 1947
    miracle worker 1962
    mirror 1975
    misfits 1961
    miss julie 1951
    mission 1986
    moana 2016
    moby dick 1956
    moliere 2007
    mom and dad 2017
    monster 2003
    monte carlo 2011
    moon 2009
    mother mary 2026
    mother of the bride 2024
    mothers day 2016
    mothers instinct 2024
    moulin rouge 2001
    mr and mrs smith 2005
    much ado about nothing 1993
    mulan 1998
    mummy 1999
    murder 1930
    murders in the rue morgue 1932
    music 2021
    mustang 2015
    mutiny 2026
    my best friend 2006
    my blue heaven 1990
    my dearest senorita 1972
    my little pony the movie 2017
    my sassy girl 2001
    my way 2011
    mysterious island 1961
    myth 2005
    naked 1993
    napoleon 2023
    narrow margin 1990
    ned kelly 2003
    neighbors 2014
    neptunes daughter 1950
    net 1995
    never let me go 2010
    new world 2006
    new years eve 2011
    next goal wins 2023
    nicholas nickleby 2002
    night and fog 1956
    night before 2015
    night moves 1975
    night of the living dead 1968
    night shift 1982
    night train 1959
    night watch 2004
    nightingale 2018
    nightmare alley 2021
    nine 2009
    nirvana 1997
    no good deed 2002
    no hard feelings 2023
    no mans land 2001
    no time to die 2021
    no way out 1987
    nobodys fool 1994
    north star 1943
    northanger abbey 2007
    nosferatu 1922
    notebook 2004
    nothing but trouble 1991
    notorious 1946
    nouvelle vague 2025
    novocaine 2025
    nun 2018
    nuremberg 2025
    obsessed 2009
    obsession 2025
    odyssey 2026
    office romance 1977
    old dark house 1932
    old guard 2020
    old man and the sea 1958
    oldboy 2003
    omen 1976
    on the beach 1959
    once upon a crime 1992
    one 2001
    one day 2011
    one week 1920
    only son 1936
    only yesterday 1991
    open season 2006
    orphan 2009
    other man 2008
    other woman 2014
    our daily bread 1934
    outcast 2014
    outfit 2022
    outlaws 2017
    outrage 2010
    over the top 1987
    over your dead body 2026
    oxygen 2021
    package 1989
    painted veil 2006
    paleface 1948
    pan tadeusz 1999
    pandoras box 1929
    paparazzi 2004
    paper man 2009
    paper tiger 2026
    papillon 1973
    paprika 2006
    parade 2011
    parasite 2019
    parent trap 1998
    parineeta 2005
    paris 2008
    passage 1979
    passenger 1975
    passengers 2015
    patriot 2000
    patriots 1933
    penelope 2006
    perfect guy 2015
    perfect strangers 2016
    persona 1966
    peter pan 1953
    phantom 1996
    phantom carriage 1921
    picnic 1955
    picture of dorian gray 1945
    pied piper 1942
    pig 2021
    pinocchio 1940
    pippi longstocking 1997
    piranha 1978
    pirate 1948
    pit and the pendulum 1961
    platform 2019
    pocahontas 1995
    point blank 1967
    point men 2001
    poison 1991
    poison ivy 1992
    poltergeist 1982
    pope joan 2009
    poseidon adventure 1972
    power 1986
    predator 1987
    premonition 2007
    presence 2024
    prey 2022
    pride 2014
    pride and prejudice 2005
    prince 2014
    prison 1948
    prize 1963
    professional 1981
    program 2015
    project x 2012
    prom 2020
    proof 2005
    proposition 2005
    protector 1985
    prowler 1981
    psycho 1960
    public enemies 2009
    public enemy 1931
    purge 2013
    puzzle 2018
    quarantine 2008
    quartet 2012
    queen 2006
    queen of sheba 1921
    queen of spades 1910
    quest 1996
    quo vadis 1951
    rabid 1977
    race 2016
    racket 1928
    rage 2014
    raid 2011
    rain 1932
    rainbow 1943
    rainmaker 1997
    ramona 1910
    rampage 2018
    ransom 1996
    rat race 2001
    raw deal 1986
    razors edge 1946
    reader 2008
    rear window 1954
    rebecca 1940
    reconstruction 2003
    red 2010
    red dust 1932
    red riding hood 2011
    red shoes 1948
    red sonja 1985
    red tent 1969
    redemption 2013
    remember 2015
    renegades 2017
    renoir 2012
    report 2019
    resident evil 2002
    restless 2011
    restoration 1995
    return 2003
    return to paradise 1998
    revolver 2005
    rings 2017
    rite 2011
    ritual 2017
    road 2009
    road to glory 1936
    road to life 1931
    robots 2005
    rocketman 2019
    rocky 1976
    rogue 2007
    roma 2018
    romance 1930
    romeo and juliet 1968
    rookie 1990
    rover 2014
    runaway 1984
    running man 1987
    running out of time 1994
    running scared 2006
    rush 2013
    sabrina 1954
    sacrifice 1986
    safe 2012
    salesman 2016
    salvador 1986
    samaritan 2022
    samson and delilah 1950
    saturday night 2024
    savages 2012
    saw 2003
    scandal 1950
    scarecrow 1973
    scarface 1983
    scary movie 2000
    scent of a woman 1992
    scoop 2006
    scream 1996
    sea 2002
    sea beast 2022
    search 1948
    season of the witch 2011
    second act 2018
    second in command 2006
    secret 2006
    secret in their eyes 2009
    secret life of walter mitty 2013
    seed 2007
    sense and sensibility 1995
    sentinel 2006
    serenity 2005
    servant 1963
    seventh heaven 1927
    shadow 1994
    shadows 1958
    shaggy dog 2006
    shall we dance 2004
    shame 2011
    she 1965
    she devil 1989
    sherlock holmes 2009
    shirley 2020
    shooter 2007
    shut in 2016
    siberia 2018
    siege 1998
    signal 2014
    silent night deadly night 1984
    silk 2007
    sinbad the sailor 1947
    sing 2016
    sing sing 2023
    sinners 2025
    sister 2012
    skin game 1931
    sky high 2005
    skyscraper 2018
    slacker 1991
    sleeping beauty 1959
    sleeping dogs 2024
    slither 2006
    smile 2022
    smilin through 1932
    sniper 1993
    snow white 2025
    snow white and the seven dwarfs 1937
    snowman 2017
    snows of kilimanjaro 1952
    sodom and gomorrah 1962
    solaris 1972
    soldier 1998
    spartacus 1960
    speed 1994
    spellbound 1945
    spider 2002
    spider man 2002
    spiral 2021
    split 2016
    spoilers 1942
    spring 1969
    spy 2015
    square 2017
    squaw man 1914
    stage fright 1950
    stagecoach 1939
    stakeout 1987
    stand and deliver 1988
    stardust 2007
    steel 1997
    stella dallas 1937
    stepford wives 2004
    stepmom 1998
    sting 1973
    stockholm 2018
    stolen 2012
    stone 2010
    stowaway 2021
    straw dogs 1971
    strays 2023
    street angel 1928
    strike 1925
    student of prague 1913
    submission 2004
    suddenly 1954
    sun 2005
    sun also rises 1957
    sunshine 2007
    super 2010
    swarm 1978
    sweet dreams 1985
    swimming pool 2003
    swing kids 1993
    switch 2010
    taboo 1999
    tag 2018
    taking of pelham one two three 1974
    talk to me 2022
    taming of the shrew 1967
    tango 1998
    tar 2022
    tarantula 1955
    tarzan 1999
    tarzan the ape man 1932
    tattoo 1968
    taxi driver 1976
    teachers pet 1958
    teen spirit 2018
    tell no one 2006
    ten commandments 1956
    terminal 2004
    terror 1963
    texas chainsaw massacre 2003
    texas rangers 2001
    thats my boy 2012
    them 1954
    therese 1986
    thick as thieves 2009
    thing 1982
    thirteen 2003
    three brothers 1981
    three faces 2018
    thursday 1998
    timbuktu 2014
    time 2006
    titanic 1997
    to be or not to be 1942
    to live 1994
    tommy 1975
    top gun 1986
    top secret 1984
    torment 1944
    toxic avenger 1984
    toy 1976
    traffic 2000
    train 1964
    transit 2018
    trap 2024
    trapped 2002
    trash 2014
    trauma 1993
    trespass 2011
    trial 1962
    triangle 2009
    trip 1967
    troll 2 1990
    trouble 2019
    truth or dare 2018
    tuner 2025
    tunnel 2016
    turning 2020
    turning point 1977
    twilight 2008
    twister 1996
    two brothers 2004
    two men in town 1973
    two soldiers 1943
    two women 1960
    ulysses 1954
    undefeated 1969
    under suspicion 2000
    under the skin 2013
    underwater 2020
    underworld 2003
    unforgiven 1992
    unholy three 1925
    uninvited 2009
    unknown 2011
    unlocked 2017
    unstoppable 2010
    unthinkable 2010
    up 2009
    valet 2006
    valiant 2005
    van gogh 1991
    vanishing point 1971
    vanity fair 2004
    vault 2021
    venom 2018
    venus 2006
    verdict 1982
    vice 2018
    viking 2016
    villain 1979
    virus 1999
    visit 2015
    visitor 2007
    volcano 1997
    volunteers 1985
    vow 2012
    wages of fear 1953
    walking tall 2004
    wanted 2008
    war and peace 1956
    war of the worlds 2005
    warrens of virginia 1915
    warrior 2011
    warriors 1979
    watcher 2000
    watchers 2024
    waterloo bridge 1940
    wave 2008
    way back 2010
    wedding banquet 1993
    wedding march 1928
    what just happened 2008
    whats love got to do with it 1993
    when a stranger calls 2006
    when in rome 2010
    where the heart is 2000
    while the city sleeps 1956
    white crow 2018
    white fang 1991
    widows 2018
    wild target 2010
    willow 1988
    wilson 1944
    wind 1928
    wings 1927
    winters tale 2014
    witch 2015
    witness 1985
    wizard of oz 1939
    wolf 1994
    wonder 2017
    wonder woman 2017
    wrong turn 2003
    x 2022
    yesterday 2019
    yours mine and ours 2005
    youth 2015
    zapped 2014
    zodiac 2007
    """)
}
