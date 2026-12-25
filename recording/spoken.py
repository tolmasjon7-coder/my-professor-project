"""How to read what a text writes with numerals and abbreviations. eSpeak, and
so the voice model, says "World War roman two" for World War II and makes one
word of EEG or RAF. (The same file is recording/spoken.py on audio-packs.)

spoken(text)  the text to read: Henry IV -> Henry the fourth, EEG -> E-E-G
canon(text)   a form in which the text and what a recogniser heard are equal
"""
import re, unicodedata

CARD = ('zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen '
        'seventeen eighteen nineteen twenty').split() + ['twenty-' + x for x in
        'one two three four five six seven eight nine'.split()]
ORD = ('zeroth first second third fourth fifth sixth seventh eighth ninth tenth eleventh twelfth thirteenth '
       'fourteenth fifteenth sixteenth seventeenth eighteenth nineteenth twentieth').split() + [
       'twenty-first', 'twenty-second', 'twenty-third']
KINGS = set('''Alexander Amenhotep Artaxerxes Benedict Boniface Calixtus Catherine Charles Claudius Clement Clovis
Constantine Cyrus Darius Demetrius Edmund Edward Elizabeth Ethelred Farouk Faruk Ferdinand Ford Francis Frederick George
Gregory Gustavus Hammerstein Harold Henry Innocent Isabella Ivan James Jeroboam John Josef Joseph Justinian Kamehameha
Leo Louis Makarios Martin Mary Mithridates Montezuma Napoleon Nebuchadnezzar Nebuchadrezzar Nicholas Nicomedes Olaf Olav
Osman Othman Otho Otto Paul Pepin Peter Philip Pius Ptolemy Rameses Ramesses Ramses Richard Robert Seleucus Shapur Sixtus
Sylvester Theodosius Urban Emanuel Vlad Wilhelm William Xerxes Carl'''.split())
COUNTED = set('''war ww salt vatican type phase chapter article angiotensin factor bowl saturn part book year volume act
stage class gravida jumada rabi anacin title section hsv hiv level psalm'''.split())
BOOKS = 'Chronicles Corinthians Esdras John Kings Maccabees Peter Samuel Thessalonians Timothy'.split()
# abbreviations that are said as words; the others are said letter by letter
WORDS = set('''NATO NASA AIDS RAM ROM SALT SWAT OPEC ALGOL MIDI LISP PET CERN OSHA WAC CAT SEAL ASEAN PIN FEMA NOAA
ENIAC BASIC PAC ANOVA GABA AMEX COBOL DARPA ARDA SHAPE CORE WASP SIDS LAN WAN SAM RISC CISC UNIX ASCII DOS REM LEM CAD
GAAP FICA AWOL WIMP NAFTA ELISA SARS RICO NIST SCID LIFO FIFO ASALA LASIK LASEK NIMBY HUD ELINT GIGO SCSI ZIP WATS NAND
NOR JEM FET EPROM FARC GUI DAT DIP AND OR NOT NO IN LOVE BOLD WAVE ACE ETA COX MIPS NICU ICAO VAT REIT GATT OLED MPEG
NSAID FISA IELTS MOMA UNO'''.split())
RESPELL = {'FICA': 'Fyka', 'GIGO': 'guy-go', 'LIFO': 'life-oh', 'FIFO': 'fife-oh', 'REIT': 'reet', 'SCID': 'skid',
           'GAAP': 'gap', 'FISA': 'fie-za', 'IELTS': 'eye-elts'}
VALUE = {}
CARD += [t if u == 'zero' else f'{t}-{u}' for t in ('thirty', 'forty') for u in CARD[:10]]
for n in range(1, 50):
    s, m = '', n
    for v, r in ((40, 'XL'), (10, 'X'), (9, 'IX'), (5, 'V'), (4, 'IV'), (1, 'I')):
        while m >= v:
            s += r; m -= v
    VALUE[s] = n
_NUM = r'(?:(?:XL|X{0,3})(?:IX|IV|V?I{0,3}))'


NOT_NUMERALS = {'xi', 'i', 'v', 'x'}  # the Greek letter; single letters


def numerals(t):
    if t.upper() in VALUE and t.islower() and t not in NOT_NUMERALS:
        return CARD[VALUE[t.upper()]]          # the entry "xiv"
    # page xxiv, xvi pages
    t = re.sub(r'\b(page )([ivx]{2,})\b', lambda m: m[1] + CARD[VALUE[m[2].upper()]], t)
    t = re.sub(r'\b([ivx]{2,})(?= (?:preliminary )?pages\b)', lambda m: CARD[VALUE[m[1].upper()]], t)
    t = re.sub(r'\bletter xi\b', 'letter zye', t)
    if re.search(r'Roman (?:numeral|way)|Roman helmet', t):
        return re.sub(r'\b[IVX]{2,}\b', lambda m: '-'.join(m[0]), t)
    t = re.sub(r'\b(I{1,3}) (?=(?:%s)\b)' % '|'.join(BOOKS),
               lambda m: ORD[len(m[1])].capitalize() + ' ', t)

    def one(m):
        w, sep, r = m[1], m[2], m[3].upper()
        if m[3].islower() and (w.lower() not in COUNTED or r == 'I'):
            return m[0]
        n = VALUE.get(r)
        if not n:
            return m[0]
        if w in KINGS and sep == ' ' and n < len(ORD):
            return f'{w} the {ORD[n]}'
        if w.lower() in COUNTED and n < len(CARD):
            return f'{w} {CARD[n]}'
        return m[0]
    t = t.replace('iron(III)', 'iron three').replace('written as XX', 'written as X-X')
    # a clock face, a floor, a page number
    t = re.sub(r'\b(to|at|marked|page was) ([IVX]{2,}|V|X)\b(?=[ ,.])',
               lambda m: f'{m[1]} {CARD[VALUE[m[2]]]}' if VALUE.get(m[2], 99) < len(CARD) and
               re.search('hand|floor|page', t) else m[0], t)
    return re.sub(r"\b([A-Za-z]+)([ -])(?=[IVXivx])(%s)(?![\w.]*\w)" % f'{_NUM}|{_NUM.lower()}', one, t)


def abbreviations(t, already=lambda w: False):
    """[already] says which are read letter by letter anyway."""
    def one(m):
        w = m[0]
        if w in RESPELL:
            return RESPELL[w]
        if w in WORDS or w in VALUE or already(w):
            return w
        # a lone A in the middle would be read as the article
        return '-'.join('Eigh' if c == 'A' else c for c in w)
    return re.sub(r'(?<![\w.&/])[A-Z]{2,5}(?!\w)', one, t)


def spoken(t, already=lambda w: False):
    return abbreviations(numerals(figures(short_forms(t))), already)


def number(n):
    """0..999,999 in words."""
    if n < 20:
        return CARD[n]
    if n < 100:
        t = 'twenty thirty forty fifty sixty seventy eighty ninety'.split()[n // 10 - 2]
        return t + (f'-{CARD[n % 10]}' if n % 10 else '')
    if n < 1000:
        return f'{CARD[n // 100]} hundred' + (f' {number(n % 100)}' if n % 100 else '')
    return f'{number(n // 1000)} thousand' + (f' {number(n % 1000)}' if n % 1000 else '')


def ordinal(n):
    w = number(n); head, last = re.match(r'(.*?)([a-z]+)$', w).groups()
    if last in CARD[:20]:
        last = ORD[CARD.index(last)]
    else:
        last = last[:-1] + 'ieth' if last.endswith('y') else last + 'th'
    return head + last


def canon(t):
    t = t.replace('’', "'")
    t = figures(short_forms(t))
    t = numerals(unicodedata.normalize('NFKD', t).encode('ascii', 'ignore').decode()
                 if not t.isascii() else t)
    for a, b in RESPELL.items():
        t = re.sub(rf'\b{re.escape(b)}\b', a, t, flags=re.I)
    t = re.sub(r'(?<=\d),(?=\d{3}\b)', '', t)
    t = re.sub(r'\b(\d{1,6})(?:st|nd|rd|th)\b', lambda m: ordinal(int(m[1])), t)
    t = re.sub(r'(?<![.\d])\b(\d{1,6})\b(?!\.\d)', lambda m: number(int(m[1])), t)
    t = re.sub(r'\bEigh\b', 'A', t)
    # E-E-G, E.E.G. and E E G are all EEG
    return re.sub(r'\b[A-Z](?:[-. ]{1,2}[A-Z]\b)+\.?', lambda m: re.sub(r'[^A-Z]', '', m[0]), t)


# --- years, money, times and units: eSpeak says "nineteen hundred and fifty
# two" for 1952, "pound one point five zero" for £1.50 and "K-M" for km
_TENS = 'twenty thirty forty fifty sixty seventy eighty ninety'.split()
UNITS = {'km': 'kilometre', 'm': 'metre', 'cm': 'centimetre', 'mm': 'millimetre', 'nm': 'nautical mile', 'ft': 'foot',
         'kg': 'kilogram', 'g': 'gram', 'mg': 'milligram', 'mcg': 'microgram', 'lb': 'pound', 't': 'tonne', 'oz': 'ounce',
         'l': 'litre', 'ml': 'millilitre', 'cl': 'centilitre', 'ms': 'millisecond', 'min.': 'minute', 'min': 'minute',
         'mins': 'minute', 'hr': 'hour', 'hrs': 'hour',
         'mph': 'mile per hour', 'kph': 'kilometre per hour', 'km/h': 'kilometre per hour', 'kt': 'knot', 'm/s': 'metre per second',
         'Hz': 'hertz', 'kHz': 'kilohertz', 'MHz': 'megahertz', 'GHz': 'gigahertz', 'THz': 'terahertz', 'dB': 'decibel', 'kb': 'kilobit',
         'KB': 'kilobyte', 'MB': 'megabyte', 'GB': 'gigabyte', 'TB': 'terabyte', 'kW': 'kilowatt', 'kWh': 'kilowatt hour',
         'MW': 'megawatt', 'mA': 'milliamp', 'mV': 'millivolt', 'kV': 'kilovolt', 'bpm': 'beat per minute', 'rpm': 'revolution per minute',
         'bps': 'basis point', 'lx': 'lux', 'lm': 'lumen', 'cc': 'c-c', 'p': 'p', 'b': 'barn', 'ha': 'hectare', 'N': 'newton', 'V': 'volt', 'W': 'watt', 'J': 'joule', 'Pa': 'pascal', 'cps': 'character per second',
         'sq km': 'square kilometre', 'km²': 'square kilometre', 'm²': 'square metre', 'm³': 'cubic metre', 'cm²': 'square centimetre'}
_SAME = {'hertz', 'kilohertz', 'megahertz', 'gigahertz', 'terahertz', 'lux', 'c-c', 'p'}
_U = '|'.join(sorted(map(re.escape, UNITS), key=len, reverse=True))
MONEY = {'£': ('pound', 'pounds'), '$': ('dollar', 'dollars'), '€': ('euro', 'euros')}
_MANY = r'thousand|million|billion|trillion'
_MONTH = 'January|February|March|April|May|June|July|August|September|October|November|December'


def year(n):
    a, b = divmod(n, 100)
    if n % 1000 == 0:
        return f'{CARD[n // 1000]} thousand'
    if n // 10 == 200:
        return f'two thousand and {CARD[b]}'
    if b == 0:
        return f'{number(a)} hundred'
    return f'{number(a)} ' + (f'oh {CARD[b]}' if b < 10 else number(b))


def decade(n):
    a, b = divmod(n, 100)
    if n == 2000:
        return 'two thousands'
    if b == 0:
        return f'{number(a)} hundreds'
    return f'{number(a)} ' + (_TENS[b // 10 - 2][:-1] + 'ies' if b >= 20 else 'tens')


def plural(u):
    if u in _SAME:
        return u
    if ' per ' in u:
        a, b = u.split(' per ', 1)
        return f'{plural(a)} per {b}'
    return 'feet' if u == 'foot' else u + 's'


def figures(t):
    # decades: the 1950s, the '60s
    t = re.sub(r"\b(1[1-9]\d0|20\d0)['’]?s\b", lambda m: decade(int(m[1])), t)
    t = re.sub(r"['’]([2-9])0s\b", lambda m: _TENS[int(m[1]) - 2][:-1] + 'ies', t)
    # money
    def money(m):
        one, many = MONEY[m[1]]; n, dec, big = m[2], m[3], m[4]
        big = {'m': 'million', 'bn': 'billion', 'k': 'thousand', 'K': 'thousand', 'M': 'million'}.get(big, big)
        after = t[m.end():]
        # a £20 note, a $3 million house, $40-a-day
        single = after[:1] == '-' or (re.search(r"\b(?:a|an|the|this|that|his|her|their|its|per|another|one|new)(?: [a-z]+)? $", t[:m.start()])
                                      and re.match(r' (?!and\b|to\b|or\b|for\b|a\b|an\b|in\b|on\b|of\b|by\b|per\b|each\b|from\b|at\b|with\b|every\b|more\b|less\b|as\b|if\b|when\b|when\b|last\b|worth\b)[a-z]', after))
        if big:
            return f'{n}{dec or ""} {big} {one if single else many}'
        if dec and len(dec) == 3:
            if n == '0':
                return f"{number(int(dec[1:]))} {'pence' if m[1] == '£' else 'cents'}"
            unit = one if n == '1' else many
            return f'{n} {unit}' + ('' if dec == '.00' else f' {number(int(dec[1:]))}')
        return f'{n}{dec or ""} {one if single or n == "1" and not dec else many}'
    t = re.sub(r'([£$€])(\d[\d,]*\d|\d)(\.\d+)?(?:\s?(%s)\b|(?<=\d)(bn|m|k|K|M)\b)?' % _MANY,
               lambda m: money(_Money(m)), t)
    # ranges: 1990-2000, 1914–18, 6–2, 10–15
    t = re.sub(r'\b((?:1[1-9]|20)\d\d)\s?[–-]\s?((?:1[1-9]|20)\d\d)\b', r'\1 to \2', t)
    t = re.sub(r'\b((?:1[1-9]|20)\d\d)[–](\d\d)\b', r'\1 to \2', t)
    # a score (2-0, 3–1) or a range (10–15)
    t = re.sub(r'(?<![\d–.-])(\d)[–-](\d)(?=[ ,.;)]|$)(?! (?:days|weeks|months|years|hours|minutes|metres|times|per))',
               lambda m: f'{CARD[int(m[1])]} ' + ('nil' if m[2] == '0' else CARD[int(m[2])]), t)
    t = re.sub(r'(?<![\d–-])(\d{1,3})–(\d{1,3})(?=%| |,|\.|$)', r'\1 to \2', t)
    t = re.sub(r'(?<![\w])[-−](?=\d)', 'minus ', t)
    # clock times
    def clock(m):
        h, mi = int(m[1]), int(m[2])
        if h > 24 or mi > 59:
            return m[0]
        return CARD[h] + (" o'clock" if mi == 0 and not re.match(r'\s?[ap]\.?m', t[m.end():]) else '' if mi == 0 else
                          f' {"oh " if mi < 10 else ""}{number(mi)}')
    t = re.sub(r'\b(\d{1,2}):(\d\d)\b(?!:)', clock, t)
    t = re.sub(r'\b(\d{1,2})\.(\d\d)(?=\s?[ap]\.?m\b)', clock, t)
    t = re.sub(r'(?<=\bat )(\d{1,2})\.([0-5][05])\b(?!%| per| m| k| c|\d)', clock, t)
    # degrees
    t = re.sub(r'(\d)\s?°\s?C\b', r'\1 degrees Celsius', t)
    t = re.sub(r'(\d)\s?°\s?F\b', r'\1 degrees Fahrenheit', t)
    t = re.sub(r'(\d)\s?°\s?([NSEW])\b', lambda m: f'{m[1]} degrees ' + {'N': 'north', 'S': 'south', 'E': 'east', 'W': 'west'}[m[2]], t)
    t = re.sub(r'(\d)\s?°', r'\1 degrees', t)
    # units
    t = re.sub(r'(\d+) kt gold', r'\1 carat gold', t).replace('mm Hg', 'millimetres of mercury')
    t = re.sub(r'\b1 kW-?hr?\b', '1 kilowatt hour', re.sub(r'(\d) nm(?= (?:across|wide|thick))', r'\1 nanometres', t))
    def unit(m):
        u = UNITS[m[2]]
        # a 5 W bulb, one 200 mg tablet
        one = m[1] == '1' or (re.search(r'\b(?:a|an|one|the|this|each) $', m.string[:m.start()]) and
                              re.match(r' (?!of\b|per\b|and\b|or\b|to\b|in\b|at\b|for\b|from\b|on\b|is\b|was\b)[a-z]', m.string[m.end():]))
        return f'{m[1]} ' + (u if one else plural(u))
    t = re.sub(r'(?<![\d.,£$€])(\d[\d,]*(?:\.\d+)?)\s?(%s)(?![\w/²³-])' % _U, lambda m: unit(m) if not (m[2] in ('b', 't', 'g', 'p', 'l', 'm') and re.match(r'\.\w', t[m.end():])) else m[0], t)
    t = re.sub(r'\b24/7\b', 'twenty-four seven', t)
    # dates: 12 March, March 12
    t = re.sub(r'(?<![\w.,:-])(?<!the )([12]?\d|3[01]) (?=(?:%s)\b)' % _MONTH, lambda m: f'the {ordinal(int(m[1]))} of ', t)
    t = re.sub(r'\b(%s) ([12]?\d|3[01])(?=[ ,.]|$)(?! (?:per|%%|years|people|times))' % _MONTH, lambda m: f'{m[1]} {ordinal(int(m[2]))}', t)
    # years, unless something is counted (1600 metres, 1024 bytes)
    def yr(m):
        n = int(m[0]); after, before = t[m.end():], t[:m.start()]
        if re.match(r' (?:metres|meters|petabytes|megabytes|bytes|kilobytes|kibibytes|millibars|hertz|rpm|revolutions|volts|watts|people|members|kilometres|miles|feet|tonnes|years|pounds|dollars|litres|grams|calories|words)\b|[%°]| per ', after):
            return m[0]
        if re.search(r'(?:£|\$|€|[\d.,/]|No\. |number |code |room |page )$', before) or re.match(r'[.,]?\d|/', after):
            return m[0]
        return year(n)
    t = re.sub(r'(?<![\w.,-])(?:1[1-9]|20)\d\d(?![\w%])', yr, t)
    t = re.sub(r'(?<=mid-)(?:1[1-9]|20)\d\d(?!\w)', yr, t)
    return t


class _Money:
    """The match with either spelling of the size (3 million, 3m) as group 4."""
    def __init__(self, m):
        self.m = m

    def __getitem__(self, i):
        return (self.m[4] or self.m[5]) if i == 4 else self.m[i]

    def start(self):
        return self.m.start()

    def end(self):
        return self.m.end()


# short forms written with a full stop or in capitals and small letters
SHORT = [(r'\bcf\.? ', 'compare '), (r'\bvs\.?(?= )', 'versus'), (r'(?<=[a-z] )v(?= [A-Z])', 'versus'), (r'\bc\. ?(?=\w)', 'circa '),
         (r'\bi\.e\.', 'that is'), (r'\be\.g\.', 'for example'), (r'\bJr\b\.?', 'Junior'), (r'\bSr\b\.?', 'Senior'), (r'\bHm\b', 'Hmm'),
         (r'\bnth\b', 'enth'), (r'\bcc(?= )', 'c-c'), (r'\bDoJ\b', 'Department of Justice'),
         *((rf'(?<=\d ){m[:n]}\b\.?(?! [A-Z]{{2}})', m) for m, n in (('January', 3), ('February', 3), ('March', 3), ('August', 3), ('September', 4),
                                                       ('October', 3), ('November', 3), ('December', 3))),
         (r'\b(\d\d)-(\d\d)(?= age)', r'\1 to \2')]


def short_forms(t):
    for a, b in SHORT:
        t = re.sub(a, b, t)
    return t
