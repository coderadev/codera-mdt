Config = {}

Config.Title = 'Los Santos MDT'
Config.Subtitle = 'Public Service Management System'

Config.Departments = {
    police = { label = 'LSPD', category = 'Law Enforcement' },
    sheriff = { label = 'BCSO', category = 'Law Enforcement' },
    statepolice = { label = 'SASP', category = 'Law Enforcement' },
    ranger = { label = 'SASPR', category = 'Law Enforcement' },
    corrections = { label = 'DOC', category = 'Law Enforcement' },
    ambulance = { label = 'EMS', category = 'Medical' },
    doctor = { label = 'DOCTOR', category = 'Medical' },
    doj = { label = 'DOJ', category = 'Judicial' },
}

Config.Categories = { 'Law Enforcement', 'Medical', 'Judicial' }

Config.Permissions = {
    { id = 'announcements.create', label = 'Create announcements', group = 'Announcements' },
    { id = 'announcements.delete', label = 'Delete announcements', group = 'Announcements' },
    { id = 'citizens.view', label = 'View citizens', group = 'Citizens' },
    { id = 'citizens.edit', label = 'Edit citizen details', group = 'Citizens' },
    { id = 'citizens.notes', label = 'Write criminal notes', group = 'Citizens' },
    { id = 'citizens.shared', label = 'Write shared notes', group = 'Citizens' },
    { id = 'citizens.create', label = 'Create citizen profiles', group = 'Citizens' },
    { id = 'staff.view', label = 'View staff', group = 'Staff' },
    { id = 'staff.edit', label = 'Edit staff', group = 'Staff' },
    { id = 'ranks.manage', label = 'Manage ranks', group = 'Settings' },
    { id = 'training.manage', label = 'Manage training ratings', group = 'Settings' },
    { id = 'bolos.manage', label = 'Manage BOLOs', group = 'BOLOs' },
    { id = 'incidents.create', label = 'Create incidents', group = 'Records' },
    { id = 'incidents.delete', label = 'Delete incidents', group = 'Records' },
    { id = 'reports.create', label = 'Create reports', group = 'Records' },
    { id = 'reports.delete', label = 'Delete reports', group = 'Records' },
    { id = 'medical.create', label = 'Create medical reports', group = 'Records' },
    { id = 'warrants.manage', label = 'Issue and void warrants', group = 'Justice' },
    { id = 'justice.process', label = 'Jail and fine citizens', group = 'Justice' },
    { id = 'docket.manage', label = 'Manage the court docket', group = 'DOJ' },
    { id = 'legislation.manage', label = 'Manage legislation', group = 'DOJ' },
    { id = 'penalcode.manage', label = 'Edit the penal code', group = 'DOJ' },
    { id = 'documents.create', label = 'Create documents', group = 'Records' },
    { id = 'vehicles.edit', label = 'Edit vehicle records', group = 'Records' },
    { id = 'training.reports', label = 'Write training reports', group = 'Records' },
    { id = 'evidence.manage', label = 'Manage evidence', group = 'Records' },
    { id = 'gallery.delete', label = 'Delete gallery photos', group = 'Records' },
    { id = 'boards.create', label = 'Create connection boards', group = 'Records' },
    { id = 'calendar.manage', label = 'Manage the calendar', group = 'Calendar' },
}

local all = {}
for _, perm in ipairs(Config.Permissions) do all[#all + 1] = perm.id end

local officer = {
    'citizens.view', 'citizens.notes', 'citizens.shared', 'staff.view', 'incidents.create', 'reports.create', 'medical.create',
    'warrants.manage', 'justice.process', 'documents.create', 'vehicles.edit', 'evidence.manage', 'boards.create', 'bolos.manage',
}
local supervisor = {
    'announcements.create', 'citizens.view', 'citizens.edit', 'citizens.notes', 'citizens.shared', 'citizens.create', 'staff.view',
    'bolos.manage', 'incidents.create', 'reports.create', 'medical.create', 'warrants.manage', 'justice.process', 'documents.create',
    'vehicles.edit', 'training.reports', 'evidence.manage', 'boards.create', 'calendar.manage',
}
local command = {}
for _, perm in ipairs(all) do
    if perm ~= 'penalcode.manage' and perm ~= 'legislation.manage' and perm ~= 'docket.manage' then command[#command + 1] = perm end
end

Config.DefaultRanks = {
    { key = 'admin', name = 'Admin', description = 'MDT Administrator', department = 'police', order = 0, perms = all },
    { key = 'police_4', name = 'Captain', description = 'Police Captain', department = 'police', order = 1, perms = command, job = 'police', grade = 4 },
    { key = 'police_3', name = 'Lieutenant', description = 'Police Lieutenant', department = 'police', order = 2, perms = command, job = 'police', grade = 3 },
    { key = 'police_2', name = 'Sergeant', description = 'Police Sergeant', department = 'police', order = 3, perms = supervisor, job = 'police', grade = 2 },
    { key = 'police_1', name = 'Officer', description = 'Police Officer', department = 'police', order = 4, perms = officer, job = 'police', grade = 1 },
    { key = 'police_0', name = 'Recruit', description = 'Police Recruit', department = 'police', order = 5, perms = officer, job = 'police', grade = 0 },
    { key = 'ambulance_3', name = 'EMS HC', description = 'EMS High Command', department = 'ambulance', order = 1, perms = command, job = 'ambulance', grade = 3 },
    { key = 'ambulance_2', name = 'Sr. EMT', description = 'Senior EMT', department = 'ambulance', order = 2, perms = supervisor, job = 'ambulance', grade = 2 },
    { key = 'ambulance_1', name = 'EMT', description = 'Emergency Medical Technician', department = 'ambulance', order = 3, perms = officer, job = 'ambulance', grade = 1 },
    { key = 'ambulance_0', name = 'Jr. EMT', description = 'Junior EMT', department = 'ambulance', order = 4, perms = officer, job = 'ambulance', grade = 0 },
}

Config.WarrantDays = 7
Config.MonthSeconds = 60
Config.MaxJailMonths = 999

Config.Jail = {
    cells = {
        vector4(1661.05, 2524.68, 45.56, 260.55),
        vector4(1650.81, 2540.58, 45.56, 230.44),
        vector4(1654.96, 2545.54, 45.56, 230.44),
        vector4(1697.11, 2525.56, 45.56, 187.21),
        vector4(1673.08, 2519.82, 45.56, 229.54),
        vector4(1666.62, 2511.37, 45.56, 233.89),
        vector4(1691.23, 2509.64, 45.56, 52.43),
    },
    yard = vector3(1690.0, 2560.0, 45.56),
    radius = 190.0,
    release = vector4(1848.13, 2586.05, 45.67, 269.5),
}

Config.Locations = {
    inspect = {
        { coords = vector3(440.57, -1014.41, 30.80), size = vec3(1.2, 1.2, 1.6), rotation = 0.0 },
        { coords = vector3(447.13, -1016.30, 30.80), size = vec3(1.2, 1.2, 1.6), rotation = 0.0 },
        { coords = vector3(444.65, -1010.33, 30.30), size = vec3(2.4, 2.4, 2.0), rotation = 0.0 },
    },
}

Config.Dispatch = {
    jobs = { 'police', 'sheriff', 'statepolice', 'ranger', 'corrections', 'ambulance', 'doctor' },
    alertSeconds = 600,
    maxAlerts = 60,
    blipSeconds = 90,
    autoDownAlert = false,
    codes = {
        shots = { code = '10-71A', title = 'Gun Shots Reported', blip = 110, color = 1, head = '#111214', chip = '#111214' },
        shotsvehicle = { code = '10-71B', title = 'Gun Shots From A Vehicle', blip = 229, color = 1, head = '#111214', chip = '#111214' },
        officerdown = { code = '10-13A', title = 'Officer Down', blip = 526, color = 1, priority = true, head = '#a3161b', chip = '#e0242b', exactArea = true },
        emsdown = { code = '10-14A', title = 'EMS Down', blip = 526, color = 1, priority = true, head = '#a3161b', chip = '#e0242b', exactArea = true },
        panic = { code = '10-13A', title = 'Panic Button', blip = 526, color = 1, priority = true, head = '#a3161b', chip = '#e0242b', exactArea = true },
        call911 = { code = '911', title = '911 Message', blip = 817, color = 1, head = '#111214', chip = '#e0242b', chipText = '#ffffff', message = true },
        call311 = { code = '311', title = '311 Message', blip = 817, color = 5, head = '#111214', chip = '#f2b01e', chipText = '#111111', message = true },
        unauthorized = { code = '10-36B', title = 'Unauthorized Vehicle', blip = 225, color = 2, head = '#1d6a3a', chip = '#1d6a3a' },
        vehicletheft = { code = '10-60', title = 'Grand Theft Auto', blip = 225, color = 5, head = '#111214', chip = '#111214' },
        fight = { code = '10-10', title = 'Fight In Progress', blip = 437, color = 5, head = '#111214', chip = '#111214' },
        atmrobbery = { code = '10-90A', title = 'ATM Robbery In Progress', blip = 108, color = 1, priority = true, head = '#111214', chip = '#111214' },
        atmpulled = { code = '10-90B', title = 'ATM Pulled From Wall', blip = 108, color = 1, priority = true, head = '#111214', chip = '#111214' },
        robbery = { code = '10-90A', title = 'Robbery In Progress', blip = 156, color = 1, priority = true, head = '#111214', chip = '#111214' },
        armedrobbery = { code = '10-31A', title = 'Robbery With A Deadly Weapon', blip = 156, color = 1, priority = true, head = '#111214', chip = '#111214' },
        shoplifting = { code = '10-31B', title = 'Store Shoplifting', blip = 52, color = 5, head = '#111214', chip = '#111214' },
        silentalarm = { code = '10-90C', title = 'Store Silent Alarm', blip = 52, color = 1, head = '#111214', chip = '#111214' },
        firearm = { code = '10-32', title = 'Person With Firearm', blip = 110, color = 1, head = '#111214', chip = '#111214' },
        injured = { code = '10-52', title = 'Injured Person', blip = 153, color = 1, head = '#111214', chip = '#111214', exactArea = true },
        storagebreakin = { code = '10-62', title = 'Storage Break-In', blip = 473, color = 1, priority = false, head = '#111214', chip = '#111214' },
        custom = { code = '10-00', title = 'Custom Alert', blip = 161, color = 3, head = '#111214', chip = '#111214' },
    },
    shotCooldown = 20,
    radioChannels = { min = 1, max = 99 },
}

Config.Radar = {
    range = 60.0,
    patrolSpeed = true,
}

Config.Camera = {
    item = 'pdcamera',
    zoomMin = 1.0,
    zoomMax = 8.0,
}

Config.Evidence = {
    casingSeconds = 1800,
    bloodSeconds = 1800,
    flashlight = `WEAPON_FLASHLIGHT`,
    pickupDistance = 1.6,
    viewDistance = 12.0,
}

Config.PenalCode = {
    { category = 'Offenses Against Persons', items = {
        { title = 'Assault & Battery', class = 'Misdemeanor', months = 10, fine = 400, desc = 'Unlawfully applying force or the threat of force against another person.' },
        { title = 'Aggravated Assault & Battery', class = 'Felony', months = 20, fine = 1200, desc = 'Assault causing serious bodily injury or committed with intent to cause it.' },
        { title = 'Assault with a Deadly Weapon', class = 'Felony', months = 30, fine = 2000, desc = 'Assault committed with a weapon or object capable of causing death.' },
        { title = 'Involuntary Manslaughter', class = 'Felony', months = 40, fine = 3500, desc = 'Unintentionally causing the death of another through criminal negligence.' },
        { title = 'Vehicular Manslaughter', class = 'Felony', months = 40, fine = 3500, desc = 'Causing the death of another while operating a motor vehicle unlawfully.' },
        { title = 'Attempted Murder of a Civilian', class = 'Felony', months = 50, fine = 5000, desc = 'Attempting to unlawfully kill a civilian with malice aforethought.' },
        { title = 'Second Degree Murder', class = 'Felony', months = 70, fine = 8000, desc = 'Intentional killing that was not premeditated.' },
        { title = 'First Degree Murder', class = 'Felony', months = 0, fine = 0, life = true, desc = 'Premeditated and deliberate unlawful killing.' },
        { title = 'Attempted Murder of a Public Servant', class = 'Felony', months = 65, fine = 7500, desc = 'Attempting to kill a public servant acting in their official duty.' },
        { title = 'Murder of a Public Servant', class = 'Felony', months = 0, fine = 0, life = true, desc = 'Unlawfully killing a public servant acting in their official duty.' },
        { title = 'Unlawful Imprisonment', class = 'Misdemeanor', months = 10, fine = 600, desc = 'Restraining a person without consent or lawful authority.' },
        { title = 'Kidnapping', class = 'Felony', months = 25, fine = 1500, desc = 'Moving or holding a person against their will by force or threat.' },
        { title = 'Kidnapping a Public Servant', class = 'Felony', months = 40, fine = 3000, desc = 'Kidnapping a public servant acting in their official duty.' },
        { title = 'Criminal Threats', class = 'Misdemeanor', months = 8, fine = 500, desc = 'Threatening to commit a crime that would result in death or great bodily injury.' },
        { title = 'Hostage Taking', class = 'Felony', months = 30, fine = 2500, desc = 'Holding a person as security for the fulfilment of demands.' },
        { title = 'Torture', class = 'Felony', months = 50, fine = 5000, desc = 'Inflicting great bodily injury for revenge, extortion or persuasion.' },
    } },
    { category = 'Offenses Involving Theft', items = {
        { title = 'Petty Theft', class = 'Infraction', months = 0, fine = 250, desc = 'Theft of property valued under $1,000.' },
        { title = 'Grand Theft', class = 'Misdemeanor', months = 10, fine = 850, desc = 'Theft of property valued at $1,000 or more.' },
        { title = 'Grand Theft Auto', class = 'Felony', months = 15, fine = 1200, desc = 'Unlawfully taking a motor vehicle belonging to another.' },
        { title = 'Receiving Stolen Property', class = 'Misdemeanor', months = 10, fine = 750, desc = 'Buying or keeping property known to be stolen.' },
        { title = 'Robbery', class = 'Felony', months = 25, fine = 1500, desc = 'Taking property from a person by force or fear.' },
        { title = 'Armed Robbery', class = 'Felony', months = 30, fine = 2500, desc = 'Robbery committed with a deadly weapon.' },
        { title = 'Burglary', class = 'Misdemeanor', months = 10, fine = 500, desc = 'Entering a structure with intent to commit theft or a felony.' },
        { title = 'Bank Robbery', class = 'Felony', months = 45, fine = 6000, desc = 'Robbing a financial institution.' },
        { title = 'Carjacking', class = 'Felony', months = 30, fine = 2000, desc = 'Taking a vehicle from its occupant by force or fear.' },
    } },
    { category = 'Offenses Involving Fraud', items = {
        { title = 'Impersonating a Public Servant', class = 'Felony', months = 20, fine = 1500, desc = 'Falsely assuming the identity or authority of a public servant.' },
        { title = 'Fraud', class = 'Misdemeanor', months = 10, fine = 800, desc = 'Deceiving another to obtain property or money.' },
        { title = 'Identity Theft', class = 'Felony', months = 20, fine = 1500, desc = 'Using personal identifying information of another without consent.' },
        { title = 'Forgery', class = 'Misdemeanor', months = 10, fine = 750, desc = 'Making or altering a document with intent to defraud.' },
        { title = 'Money Laundering', class = 'Felony', months = 25, fine = 5000, desc = 'Concealing the origins of illegally obtained money.' },
        { title = 'Bribery of a Public Servant', class = 'Felony', months = 20, fine = 3500, desc = 'Offering anything of value to influence a public servant.' },
    } },
    { category = 'Offenses Involving Damage to Property', items = {
        { title = 'Trespassing', class = 'Misdemeanor', months = 5, fine = 300, desc = 'Entering or remaining on property without permission.' },
        { title = 'Trespassing within a Restricted Facility', class = 'Felony', months = 15, fine = 1500, desc = 'Unauthorised entry into a government or restricted facility.' },
        { title = 'Vandalism', class = 'Misdemeanor', months = 5, fine = 350, desc = 'Damaging or defacing property belonging to another.' },
        { title = 'Vandalism of Government Property', class = 'Felony', months = 15, fine = 1500, desc = 'Damaging or defacing government property.' },
        { title = 'Arson', class = 'Felony', months = 20, fine = 1500, desc = 'Wilfully setting fire to a structure, vehicle or land.' },
    } },
    { category = 'Offenses Against Public Decency', items = {
        { title = 'Indecent Exposure', class = 'Misdemeanor', months = 5, fine = 250, desc = 'Exposing oneself in a public place.' },
        { title = 'Prostitution', class = 'Misdemeanor', months = 5, fine = 250, desc = 'Engaging in sexual conduct in exchange for compensation.' },
        { title = 'Disorderly Conduct', class = 'Infraction', months = 0, fine = 250, desc = 'Behaviour that disturbs the public peace.' },
        { title = 'Public Intoxication', class = 'Infraction', months = 0, fine = 200, desc = 'Being under the influence in public to the point of being a danger.' },
        { title = 'Harassment', class = 'Misdemeanor', months = 8, fine = 500, desc = 'A course of conduct that seriously alarms or annoys another.' },
        { title = 'Stalking', class = 'Felony', months = 15, fine = 1000, desc = 'Repeatedly following or harassing another and making credible threats.' },
    } },
    { category = 'Offenses Against Public Justice', items = {
        { title = 'Contempt of Court', class = 'Misdemeanor', months = 15, fine = 1000, desc = 'Disobeying or disrespecting the authority of the court.' },
        { title = 'Failure to Appear', class = 'Misdemeanor', months = 10, fine = 1000, desc = 'Failing to appear in court when legally required.' },
        { title = 'Obstruction of Justice', class = 'Misdemeanor', months = 10, fine = 650, desc = 'Interfering with the administration of justice.' },
        { title = 'Resisting a Peace Officer', class = 'Misdemeanor', months = 10, fine = 500, desc = 'Resisting, delaying or obstructing a peace officer.' },
        { title = 'Evading a Peace Officer', class = 'Misdemeanor', months = 10, fine = 400, desc = 'Fleeing on foot from a peace officer.' },
        { title = 'Reckless Evading', class = 'Felony', months = 15, fine = 800, desc = 'Fleeing a peace officer in a vehicle with wanton disregard for safety.' },
        { title = 'Failure to Identify', class = 'Misdemeanor', months = 5, fine = 400, desc = 'Refusing to identify oneself to a peace officer when lawfully required.' },
        { title = 'False Report', class = 'Misdemeanor', months = 10, fine = 750, desc = 'Knowingly making a false report of a crime or emergency.' },
        { title = 'Perjury', class = 'Felony', months = 20, fine = 2000, desc = 'Wilfully stating a falsehood under oath.' },
        { title = 'Violation of Probation', class = 'Misdemeanor', months = 15, fine = 1000, desc = 'Breaking the terms of a probation order.' },
        { title = 'Escaping Custody', class = 'Felony', months = 20, fine = 1200, desc = 'Escaping from lawful custody or a correctional facility.' },
        { title = 'Aiding and Abetting', class = 'Misdemeanor', months = 10, fine = 500, desc = 'Knowingly assisting another in committing a crime.' },
    } },
    { category = 'Offenses Against Public Peace', items = {
        { title = 'Disturbing the Peace', class = 'Infraction', months = 0, fine = 300, desc = 'Unlawfully fighting, making loud noise or using offensive words in public.' },
        { title = 'Unlawful Assembly', class = 'Misdemeanor', months = 10, fine = 500, desc = 'Gathering to commit an unlawful act and refusing to disperse.' },
        { title = 'Inciting a Riot', class = 'Felony', months = 25, fine = 1500, desc = 'Urging others to riot with intent to cause violence.' },
        { title = 'Terrorism', class = 'Felony', months = 0, fine = 0, life = true, desc = 'Using violence or intimidation in pursuit of political aims.' },
    } },
    { category = 'Offenses Against Public Health and Safety', items = {
        { title = 'Possession of a Controlled Substance', class = 'Misdemeanor', months = 5, fine = 400, desc = 'Possessing a controlled substance without a prescription.' },
        { title = 'Possession with Intent to Distribute', class = 'Felony', months = 20, fine = 1500, desc = 'Possessing a controlled substance in a quantity indicating sale.' },
        { title = 'Sale of a Controlled Substance', class = 'Felony', months = 25, fine = 2000, desc = 'Selling or offering to sell a controlled substance.' },
        { title = 'Manufacture of a Controlled Substance', class = 'Felony', months = 30, fine = 3500, desc = 'Producing or cultivating a controlled substance.' },
        { title = 'Possession of Drug Paraphernalia', class = 'Infraction', months = 0, fine = 300, desc = 'Possessing equipment used to consume or produce drugs.' },
        { title = 'Animal Cruelty', class = 'Misdemeanor', months = 10, fine = 750, desc = 'Maliciously harming or neglecting an animal.' },
    } },
    { category = 'Offenses Involving Weapons', items = {
        { title = 'Brandishing a Firearm', class = 'Misdemeanor', months = 10, fine = 500, desc = 'Drawing or exhibiting a firearm in a threatening manner.' },
        { title = 'Possession of an Unlicensed Firearm', class = 'Misdemeanor', months = 10, fine = 750, desc = 'Possessing a firearm without a valid weapons license.' },
        { title = 'Possession of a Prohibited Weapon', class = 'Felony', months = 20, fine = 2000, desc = 'Possessing a class 2 weapon or automatic firearm.' },
        { title = 'Weapons Trafficking', class = 'Felony', months = 35, fine = 4000, desc = 'Selling or transporting firearms illegally.' },
        { title = 'Discharge of a Firearm in Public', class = 'Misdemeanor', months = 10, fine = 750, desc = 'Discharging a firearm in a public place without justification.' },
        { title = 'Possession of Explosive Devices', class = 'Felony', months = 30, fine = 3000, desc = 'Possessing any explosive or incendiary device.' },
        { title = 'Carrying a Concealed Weapon', class = 'Misdemeanor', months = 8, fine = 500, desc = 'Carrying a concealed firearm without a concealed carry permit.' },
    } },
    { category = 'Offenses Involving the Operation of a Vehicle', items = {
        { title = 'Speeding', class = 'Infraction', months = 0, fine = 200, points = 1, desc = 'Exceeding the posted speed limit.' },
        { title = 'Excessive Speeding', class = 'Infraction', months = 0, fine = 500, points = 2, desc = 'Exceeding the speed limit by more than 35 mph.' },
        { title = 'Reckless Driving', class = 'Misdemeanor', months = 5, fine = 750, points = 3, desc = 'Driving with wilful disregard for the safety of persons or property.' },
        { title = 'Driving Under the Influence', class = 'Misdemeanor', months = 5, fine = 800, points = 3, desc = 'Operating a vehicle while impaired by alcohol or drugs.' },
        { title = 'Hit and Run', class = 'Misdemeanor', months = 10, fine = 750, points = 4, desc = 'Leaving the scene of a collision without stopping.' },
        { title = 'Driving Without a License', class = 'Infraction', months = 0, fine = 500, desc = 'Operating a motor vehicle without a valid license.' },
        { title = 'Driving with a Suspended License', class = 'Misdemeanor', months = 5, fine = 750, desc = 'Operating a motor vehicle while the license is suspended.' },
        { title = 'Failure to Yield to an Emergency Vehicle', class = 'Infraction', months = 0, fine = 300, points = 1, desc = 'Failing to pull over for an emergency vehicle.' },
        { title = 'Running a Red Light', class = 'Infraction', months = 0, fine = 200, points = 1, desc = 'Failing to stop at a red traffic signal.' },
        { title = 'Illegal Parking', class = 'Infraction', months = 0, fine = 150, desc = 'Parking in a prohibited area.' },
        { title = 'Unroadworthy Vehicle', class = 'Infraction', months = 0, fine = 250, desc = 'Operating a vehicle that is not in a safe condition.' },
        { title = 'Illegal Window Tint', class = 'Infraction', months = 0, fine = 150, desc = 'Front windows tinted beyond the legal limit.' },
    } },
}

Config.Tablet = {
    dict = 'amb@code_human_in_bus_passenger_idles@female@tablet@base',
    anim = 'base',
    prop = 'prop_cs_tablet',
    bone = 60309,
    offset = vector3(0.03, 0.002, -0.0),
    rotation = vector3(10.0, 160.0, 0.0),
}
