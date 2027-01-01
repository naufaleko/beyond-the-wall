--!strict

export type SoundVariant = {
	Id: string,
	Seek: number,
	Gain: number,
}

local SoundVariants = {}

SoundVariants.PITCH_MIN = 0.82
SoundVariants.PITCH_MAX = 1.18

local VARIANTS_BY_KEY: { [string]: { SoundVariant } } = {
	Swish = {
		{ Id = "rbxassetid://120464067328995", Seek = 0.00, Gain = 1.11 },
		{ Id = "rbxassetid://134400182046051", Seek = 0.00, Gain = 1.11 },
		{ Id = "rbxassetid://83731930168734", Seek = 0.00, Gain = 1.11 },
		{ Id = "rbxassetid://116458402582482", Seek = 0.00, Gain = 1.11 },
	},
	HeavyWhoosh = {
		{ Id = "rbxassetid://72693864320055", Seek = 0.00, Gain = 0.40 },
		{ Id = "rbxassetid://133810837056687", Seek = 0.00, Gain = 0.40 },
		{ Id = "rbxassetid://118781372012998", Seek = 0.00, Gain = 0.40 },
		{ Id = "rbxassetid://137312867958991", Seek = 0.00, Gain = 0.40 },
	},
	MetalHitA = {
		{ Id = "rbxassetid://107549427472027", Seek = 0.00, Gain = 1.41 },
		{ Id = "rbxassetid://134432888004604", Seek = 0.00, Gain = 1.41 },
		{ Id = "rbxassetid://70868394335937", Seek = 0.00, Gain = 1.41 },
		{ Id = "rbxassetid://74871893225870", Seek = 0.00, Gain = 1.41 },
	},
	MetalHitB = {
		{ Id = "rbxassetid://110301343176747", Seek = 0.00, Gain = 1.31 },
		{ Id = "rbxassetid://76934276669464", Seek = 0.00, Gain = 1.31 },
		{ Id = "rbxassetid://128848102514983", Seek = 0.00, Gain = 1.31 },
		{ Id = "rbxassetid://131059283022360", Seek = 0.00, Gain = 1.31 },
	},
	MetalImpact = {
		{ Id = "rbxassetid://101183014305312", Seek = 0.00, Gain = 1.39 },
		{ Id = "rbxassetid://125099521903732", Seek = 0.00, Gain = 1.39 },
		{ Id = "rbxassetid://109443851525417", Seek = 0.00, Gain = 1.39 },
		{ Id = "rbxassetid://138155714326005", Seek = 0.00, Gain = 1.39 },
	},
	MetalDuel = {
		{ Id = "rbxassetid://82605352488679", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://136350044585883", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://112091667308622", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://72856920177319", Seek = 0.00, Gain = 1.60 },
	},
	SteelDraw = {
		{ Id = "rbxassetid://73354233906828", Seek = 0.00, Gain = 0.30 },
		{ Id = "rbxassetid://106816926457337", Seek = 0.00, Gain = 0.30 },
		{ Id = "rbxassetid://109837946172755", Seek = 0.00, Gain = 0.30 },
		{ Id = "rbxassetid://82421606350404", Seek = 0.00, Gain = 0.30 },
	},
	SteelShift = {
		{ Id = "rbxassetid://102463119570677", Seek = 0.00, Gain = 1.38 },
		{ Id = "rbxassetid://93016326940519", Seek = 0.00, Gain = 1.38 },
		{ Id = "rbxassetid://125562004251678", Seek = 0.00, Gain = 1.38 },
		{ Id = "rbxassetid://73665622649488", Seek = 0.00, Gain = 1.38 },
	},
	ShieldBreakMetal = {
		{ Id = "rbxassetid://128883526907490", Seek = 0.00, Gain = 1.19 },
		{ Id = "rbxassetid://89871539835984", Seek = 0.00, Gain = 1.19 },
		{ Id = "rbxassetid://123188073036663", Seek = 0.00, Gain = 1.19 },
		{ Id = "rbxassetid://94271846114145", Seek = 0.00, Gain = 1.19 },
	},
	FleshSlashA = {
		{ Id = "rbxassetid://105071662388998", Seek = 0.00, Gain = 0.38 },
		{ Id = "rbxassetid://77077807033924", Seek = 0.00, Gain = 0.38 },
		{ Id = "rbxassetid://135218501222717", Seek = 0.00, Gain = 0.38 },
		{ Id = "rbxassetid://138551122514970", Seek = 0.00, Gain = 0.38 },
	},
	FleshSlashB = {
		{ Id = "rbxassetid://110866467284070", Seek = 0.00, Gain = 0.44 },
		{ Id = "rbxassetid://93516462195042", Seek = 0.00, Gain = 0.44 },
		{ Id = "rbxassetid://82730888678305", Seek = 0.00, Gain = 0.44 },
		{ Id = "rbxassetid://101755191196189", Seek = 0.00, Gain = 0.44 },
	},
	FleshSlashC = {
		{ Id = "rbxassetid://98802829590319", Seek = 0.00, Gain = 0.44 },
		{ Id = "rbxassetid://127742832832280", Seek = 0.00, Gain = 0.44 },
		{ Id = "rbxassetid://94968723612622", Seek = 0.00, Gain = 0.44 },
		{ Id = "rbxassetid://75671166139661", Seek = 0.00, Gain = 0.44 },
	},
	FleshSlashD = {
		{ Id = "rbxassetid://103820459246940", Seek = 0.00, Gain = 0.37 },
		{ Id = "rbxassetid://73574136998539", Seek = 0.00, Gain = 0.37 },
		{ Id = "rbxassetid://131469090725047", Seek = 0.00, Gain = 0.37 },
		{ Id = "rbxassetid://132877398307427", Seek = 0.00, Gain = 0.37 },
	},
	FleshStabA = {
		{ Id = "rbxassetid://116950610726095", Seek = 0.00, Gain = 0.74 },
		{ Id = "rbxassetid://138862225900517", Seek = 0.00, Gain = 0.74 },
		{ Id = "rbxassetid://122684838646859", Seek = 0.00, Gain = 0.74 },
		{ Id = "rbxassetid://118030603079812", Seek = 0.00, Gain = 0.74 },
	},
	FleshStabB = {
		{ Id = "rbxassetid://74919221263893", Seek = 0.00, Gain = 0.48 },
		{ Id = "rbxassetid://78944840968935", Seek = 0.00, Gain = 0.48 },
		{ Id = "rbxassetid://115584504673942", Seek = 0.00, Gain = 0.48 },
		{ Id = "rbxassetid://123510240795672", Seek = 0.00, Gain = 0.48 },
	},
	SquishyBoneA = {
		{ Id = "rbxassetid://99261984047002", Seek = 0.00, Gain = 0.38 },
		{ Id = "rbxassetid://93975878716350", Seek = 0.00, Gain = 0.38 },
		{ Id = "rbxassetid://99376143140196", Seek = 0.00, Gain = 0.38 },
		{ Id = "rbxassetid://76641434507481", Seek = 0.00, Gain = 0.38 },
	},
	SquishyBoneB = {
		{ Id = "rbxassetid://75945360343343", Seek = 0.00, Gain = 0.49 },
		{ Id = "rbxassetid://105342732236433", Seek = 0.00, Gain = 0.49 },
		{ Id = "rbxassetid://104083318100477", Seek = 0.00, Gain = 0.49 },
		{ Id = "rbxassetid://123212202239792", Seek = 0.00, Gain = 0.49 },
	},
	BoneCrack = {
		{ Id = "rbxassetid://129788539585948", Seek = 0.00, Gain = 1.45 },
		{ Id = "rbxassetid://80518666895931", Seek = 0.00, Gain = 1.45 },
		{ Id = "rbxassetid://73819339239960", Seek = 0.00, Gain = 1.45 },
		{ Id = "rbxassetid://105259932123284", Seek = 0.00, Gain = 1.45 },
	},
	BootKickA = {
		{ Id = "rbxassetid://123053923143224", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://111766277374429", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://73443021265027", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://98888601120288", Seek = 0.00, Gain = 0.54 },
	},
	BootKickB = {
		{ Id = "rbxassetid://91286864974868", Seek = 0.00, Gain = 0.62 },
		{ Id = "rbxassetid://126372357871083", Seek = 0.00, Gain = 0.62 },
		{ Id = "rbxassetid://131678217120833", Seek = 0.00, Gain = 0.62 },
		{ Id = "rbxassetid://78513143756451", Seek = 0.00, Gain = 0.62 },
	},
	BodyImpact = {
		{ Id = "rbxassetid://93003472868143", Seek = 0.00, Gain = 1.23 },
		{ Id = "rbxassetid://132857446986642", Seek = 0.00, Gain = 1.23 },
		{ Id = "rbxassetid://98570319120057", Seek = 0.00, Gain = 1.23 },
		{ Id = "rbxassetid://115161679874269", Seek = 0.00, Gain = 1.23 },
	},
	BodyThudHeavy = {
		{ Id = "rbxassetid://104110896546900", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://98646249169605", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://125166995900278", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://71512025718907", Seek = 0.00, Gain = 1.60 },
	},
	BodyThudCrack = {
		{ Id = "rbxassetid://102767344839652", Seek = 0.00, Gain = 0.99 },
		{ Id = "rbxassetid://98784946307522", Seek = 0.00, Gain = 0.99 },
		{ Id = "rbxassetid://90905640092269", Seek = 0.00, Gain = 0.99 },
		{ Id = "rbxassetid://107883885172058", Seek = 0.00, Gain = 0.99 },
	},
	BreathExhale = {
		{ Id = "rbxassetid://134964776037070", Seek = 0.00, Gain = 0.30 },
		{ Id = "rbxassetid://79232948479315", Seek = 0.00, Gain = 0.30 },
		{ Id = "rbxassetid://90142147602725", Seek = 0.00, Gain = 0.30 },
		{ Id = "rbxassetid://128963733552542", Seek = 0.00, Gain = 0.30 },
	},
	BreathGasp = {
		{ Id = "rbxassetid://115780858041826", Seek = 0.00, Gain = 1.06 },
		{ Id = "rbxassetid://99137118793398", Seek = 0.00, Gain = 1.06 },
		{ Id = "rbxassetid://97194175018885", Seek = 0.00, Gain = 1.06 },
		{ Id = "rbxassetid://118090113290764", Seek = 0.00, Gain = 1.06 },
	},
	PistolFireA = {
		{ Id = "rbxassetid://136207850131430", Seek = 0.00, Gain = 0.97 },
		{ Id = "rbxassetid://117880724736664", Seek = 0.00, Gain = 0.97 },
		{ Id = "rbxassetid://91816502257929", Seek = 0.00, Gain = 0.97 },
		{ Id = "rbxassetid://111998017689452", Seek = 0.00, Gain = 0.97 },
	},
	PistolFireB = {
		{ Id = "rbxassetid://104009229372371", Seek = 0.00, Gain = 0.99 },
		{ Id = "rbxassetid://83534818913419", Seek = 0.00, Gain = 0.99 },
		{ Id = "rbxassetid://79112228250113", Seek = 0.00, Gain = 0.99 },
		{ Id = "rbxassetid://85222603920426", Seek = 0.00, Gain = 0.99 },
	},
	RifleFire = {
		{ Id = "rbxassetid://131908716308188", Seek = 0.00, Gain = 1.27 },
		{ Id = "rbxassetid://137621247003589", Seek = 0.00, Gain = 1.27 },
		{ Id = "rbxassetid://90562567034251", Seek = 0.00, Gain = 1.27 },
		{ Id = "rbxassetid://129832519805668", Seek = 0.00, Gain = 1.27 },
	},
	RifleCrack = {
		{ Id = "rbxassetid://99418202163874", Seek = 0.00, Gain = 1.45 },
		{ Id = "rbxassetid://97496276752693", Seek = 0.00, Gain = 1.45 },
		{ Id = "rbxassetid://112731718883925", Seek = 0.00, Gain = 1.45 },
		{ Id = "rbxassetid://138732206575338", Seek = 0.00, Gain = 1.45 },
	},
	SniperFire = {
		{ Id = "rbxassetid://112455489337236", Seek = 0.00, Gain = 0.92 },
		{ Id = "rbxassetid://131783503594467", Seek = 0.00, Gain = 0.92 },
		{ Id = "rbxassetid://135328193377893", Seek = 0.00, Gain = 0.92 },
		{ Id = "rbxassetid://73604202436238", Seek = 0.00, Gain = 0.92 },
	},
	ShotgunFireCore = {
		{ Id = "rbxassetid://101812687049761", Seek = 0.00, Gain = 0.80 },
		{ Id = "rbxassetid://98929617026172", Seek = 0.00, Gain = 0.80 },
		{ Id = "rbxassetid://130470558836503", Seek = 0.00, Gain = 0.80 },
		{ Id = "rbxassetid://117355319242761", Seek = 0.00, Gain = 0.80 },
	},
	ShotgunFireHeavyA = {
		{ Id = "rbxassetid://135655119115824", Seek = 0.00, Gain = 0.86 },
		{ Id = "rbxassetid://81888955197902", Seek = 0.00, Gain = 0.86 },
		{ Id = "rbxassetid://110744605670130", Seek = 0.00, Gain = 0.86 },
		{ Id = "rbxassetid://74201828432086", Seek = 0.00, Gain = 0.86 },
	},
	ShotgunFireHeavyB = {
		{ Id = "rbxassetid://72377217005796", Seek = 0.00, Gain = 0.72 },
		{ Id = "rbxassetid://121190512005052", Seek = 0.00, Gain = 0.72 },
		{ Id = "rbxassetid://132884447351004", Seek = 0.00, Gain = 0.72 },
		{ Id = "rbxassetid://75167037576679", Seek = 0.00, Gain = 0.72 },
	},
	SMGFireA = {
		{ Id = "rbxassetid://126153386167420", Seek = 0.00, Gain = 0.94 },
		{ Id = "rbxassetid://116537511555642", Seek = 0.00, Gain = 0.94 },
		{ Id = "rbxassetid://124392848029959", Seek = 0.00, Gain = 0.94 },
		{ Id = "rbxassetid://83307233254991", Seek = 0.00, Gain = 0.94 },
	},
	SMGFireB = {
		{ Id = "rbxassetid://73837128834542", Seek = 0.00, Gain = 0.95 },
		{ Id = "rbxassetid://93778531501802", Seek = 0.00, Gain = 0.95 },
		{ Id = "rbxassetid://131428028420341", Seek = 0.00, Gain = 0.95 },
		{ Id = "rbxassetid://93362901672026", Seek = 0.00, Gain = 0.95 },
	},
	GunMechSnap = {
		{ Id = "rbxassetid://95265458864851", Seek = 0.00, Gain = 1.32 },
		{ Id = "rbxassetid://137292355511202", Seek = 0.00, Gain = 1.32 },
		{ Id = "rbxassetid://126206579858762", Seek = 0.00, Gain = 1.32 },
		{ Id = "rbxassetid://99976835283132", Seek = 0.00, Gain = 1.32 },
	},
	GunOutdoorTail = {
		{ Id = "rbxassetid://82481430037429", Seek = 0.00, Gain = 0.48 },
		{ Id = "rbxassetid://105944217693538", Seek = 0.00, Gain = 0.48 },
		{ Id = "rbxassetid://121188144881649", Seek = 0.00, Gain = 0.48 },
		{ Id = "rbxassetid://101572040402626", Seek = 0.00, Gain = 0.48 },
	},
	FinisherGunExec = {
		{ Id = "rbxassetid://124894984996837", Seek = 0.00, Gain = 1.17 },
		{ Id = "rbxassetid://138318832279514", Seek = 0.00, Gain = 1.17 },
		{ Id = "rbxassetid://74068767782248", Seek = 0.00, Gain = 1.17 },
		{ Id = "rbxassetid://127674867071132", Seek = 0.00, Gain = 1.17 },
	},
	GunDryFire = {
		{ Id = "rbxassetid://132886514220310", Seek = 0.00, Gain = 0.66 },
		{ Id = "rbxassetid://73099725569609", Seek = 0.00, Gain = 0.66 },
		{ Id = "rbxassetid://129158474286037", Seek = 0.00, Gain = 0.66 },
		{ Id = "rbxassetid://72387813908632", Seek = 0.00, Gain = 0.66 },
	},
	GunEquip = {
		{ Id = "rbxassetid://77466323900454", Seek = 0.00, Gain = 0.58 },
		{ Id = "rbxassetid://89867773198095", Seek = 0.00, Gain = 0.58 },
		{ Id = "rbxassetid://82460731715867", Seek = 0.00, Gain = 0.58 },
		{ Id = "rbxassetid://106244392810879", Seek = 0.00, Gain = 0.58 },
	},
	GunLatchClick = {
		{ Id = "rbxassetid://80251902377426", Seek = 0.00, Gain = 0.93 },
		{ Id = "rbxassetid://87211372593523", Seek = 0.00, Gain = 0.93 },
		{ Id = "rbxassetid://122617079032335", Seek = 0.00, Gain = 0.93 },
		{ Id = "rbxassetid://94544873750424", Seek = 0.00, Gain = 0.93 },
	},
	GunMagOut = {
		{ Id = "rbxassetid://94618483253143", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://111176341338781", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://133711245355252", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://133505263736747", Seek = 0.00, Gain = 1.60 },
	},
	GunMagIn = {
		{ Id = "rbxassetid://99634377556988", Seek = 0.00, Gain = 0.56 },
		{ Id = "rbxassetid://133557668222513", Seek = 0.00, Gain = 0.56 },
		{ Id = "rbxassetid://82601612780985", Seek = 0.00, Gain = 0.56 },
		{ Id = "rbxassetid://86822426156278", Seek = 0.00, Gain = 0.56 },
	},
	GunMagSlap = {
		{ Id = "rbxassetid://139379021561377", Seek = 0.00, Gain = 1.36 },
		{ Id = "rbxassetid://76816644311947", Seek = 0.00, Gain = 1.36 },
		{ Id = "rbxassetid://133906267143987", Seek = 0.00, Gain = 1.36 },
	},
	GunShellInsert = {
		{ Id = "rbxassetid://101254926835890", Seek = 0.00, Gain = 0.67 },
		{ Id = "rbxassetid://90409655231017", Seek = 0.00, Gain = 0.67 },
		{ Id = "rbxassetid://84168267586198", Seek = 0.00, Gain = 0.67 },
		{ Id = "rbxassetid://103772222315632", Seek = 0.00, Gain = 0.67 },
	},
	GunSlideRack = {
		{ Id = "rbxassetid://134409945719956", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://135949585719285", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://116747453470422", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://78481086071829", Seek = 0.00, Gain = 1.60 },
	},
	GunBoltSlap = {
		{ Id = "rbxassetid://109013406272154", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://106753313989527", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://105157431683549", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://112504750241852", Seek = 0.00, Gain = 1.60 },
	},
	ShotgunPumpBack = {
		{ Id = "rbxassetid://122233575456915", Seek = 0.00, Gain = 1.58 },
		{ Id = "rbxassetid://76880801115686", Seek = 0.00, Gain = 1.58 },
		{ Id = "rbxassetid://134045565976918", Seek = 0.00, Gain = 1.58 },
		{ Id = "rbxassetid://100940916447149", Seek = 0.00, Gain = 1.58 },
	},
	ShotgunPumpForward = {
		{ Id = "rbxassetid://77598632963040", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://114785440218587", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://107853881038756", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://82954643353953", Seek = 0.00, Gain = 1.60 },
	},
	GunTacticalTopUp = {
		{ Id = "rbxassetid://73149293926527", Seek = 0.00, Gain = 0.61 },
		{ Id = "rbxassetid://99900327726967", Seek = 0.00, Gain = 0.61 },
		{ Id = "rbxassetid://124465234419211", Seek = 0.00, Gain = 0.61 },
		{ Id = "rbxassetid://126264454525493", Seek = 0.00, Gain = 0.61 },
	},
	ShellCasingDrop = {
		{ Id = "rbxassetid://110093383543139", Seek = 0.00, Gain = 0.35 },
		{ Id = "rbxassetid://129344248467154", Seek = 0.00, Gain = 0.35 },
		{ Id = "rbxassetid://75656639261838", Seek = 0.00, Gain = 0.35 },
		{ Id = "rbxassetid://87683407938547", Seek = 0.00, Gain = 0.35 },
	},
	BulletHitFleshA = {
		{ Id = "rbxassetid://119395836120909", Seek = 0.00, Gain = 0.77 },
		{ Id = "rbxassetid://91340919028703", Seek = 0.00, Gain = 0.77 },
		{ Id = "rbxassetid://125799719387408", Seek = 0.00, Gain = 0.77 },
		{ Id = "rbxassetid://109743864173065", Seek = 0.00, Gain = 0.77 },
	},
	BulletHitFleshB = {
		{ Id = "rbxassetid://137245307906537", Seek = 0.00, Gain = 0.92 },
		{ Id = "rbxassetid://128804025106860", Seek = 0.00, Gain = 0.92 },
		{ Id = "rbxassetid://100614385538207", Seek = 0.00, Gain = 0.92 },
		{ Id = "rbxassetid://119352759635780", Seek = 0.00, Gain = 0.92 },
	},
	BulletHitFleshC = {
		{ Id = "rbxassetid://106253480825167", Seek = 0.00, Gain = 1.12 },
		{ Id = "rbxassetid://120723099946896", Seek = 0.00, Gain = 1.12 },
		{ Id = "rbxassetid://85320374817860", Seek = 0.00, Gain = 1.12 },
		{ Id = "rbxassetid://118605182983532", Seek = 0.00, Gain = 1.12 },
	},
	BulletClothTapA = {
		{ Id = "rbxassetid://137365521168886", Seek = 0.00, Gain = 0.98 },
		{ Id = "rbxassetid://90512403114553", Seek = 0.00, Gain = 0.98 },
		{ Id = "rbxassetid://74156227334908", Seek = 0.00, Gain = 0.98 },
		{ Id = "rbxassetid://98387300832571", Seek = 0.00, Gain = 0.98 },
	},
	BulletClothTapB = {
		{ Id = "rbxassetid://84225620339267", Seek = 0.00, Gain = 1.29 },
		{ Id = "rbxassetid://91101531607873", Seek = 0.00, Gain = 1.29 },
		{ Id = "rbxassetid://85537875397426", Seek = 0.00, Gain = 1.29 },
		{ Id = "rbxassetid://89815203845213", Seek = 0.00, Gain = 1.29 },
	},
	BulletClothTapC = {
		{ Id = "rbxassetid://84630307058948", Seek = 0.00, Gain = 0.71 },
		{ Id = "rbxassetid://76105526773951", Seek = 0.00, Gain = 0.71 },
		{ Id = "rbxassetid://128744202161589", Seek = 0.00, Gain = 0.71 },
		{ Id = "rbxassetid://84570308318142", Seek = 0.00, Gain = 0.71 },
	},
	BulletVestCoat = {
		{ Id = "rbxassetid://87430154289687", Seek = 0.00, Gain = 1.02 },
		{ Id = "rbxassetid://101856037984508", Seek = 0.00, Gain = 1.02 },
	},
	BulletHitHeadshotLatch = {
		{ Id = "rbxassetid://74712693943270", Seek = 0.00, Gain = 0.65 },
		{ Id = "rbxassetid://131781034734693", Seek = 0.00, Gain = 0.65 },
		{ Id = "rbxassetid://107874168599308", Seek = 0.00, Gain = 0.65 },
		{ Id = "rbxassetid://88449092957893", Seek = 0.00, Gain = 0.65 },
	},
	BulletHitMetal = {
		{ Id = "rbxassetid://80189994728003", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://81371517547011", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://83181011977984", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://103911172975043", Seek = 0.00, Gain = 1.60 },
	},
	BulletMetalPingA = {
		{ Id = "rbxassetid://85306596397742", Seek = 0.00, Gain = 1.03 },
		{ Id = "rbxassetid://116449055542564", Seek = 0.00, Gain = 1.03 },
		{ Id = "rbxassetid://125787302653762", Seek = 0.00, Gain = 1.03 },
		{ Id = "rbxassetid://104064739142452", Seek = 0.00, Gain = 1.03 },
	},
	BulletMetalPingB = {
		{ Id = "rbxassetid://83717754585718", Seek = 0.00, Gain = 1.33 },
		{ Id = "rbxassetid://127056510932147", Seek = 0.00, Gain = 1.33 },
		{ Id = "rbxassetid://101535144857240", Seek = 0.00, Gain = 1.33 },
		{ Id = "rbxassetid://79130456782504", Seek = 0.00, Gain = 1.33 },
	},
	BulletHitMetalScatter = {
		{ Id = "rbxassetid://73907679907318", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://88196232537318", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://90090529733177", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://80450604597009", Seek = 0.00, Gain = 1.60 },
	},
	BulletHitDirtStoneA = {
		{ Id = "rbxassetid://94899616615485", Seek = 0.00, Gain = 0.70 },
		{ Id = "rbxassetid://118260803953854", Seek = 0.00, Gain = 0.70 },
		{ Id = "rbxassetid://136287865955345", Seek = 0.00, Gain = 0.70 },
		{ Id = "rbxassetid://81653539251693", Seek = 0.00, Gain = 0.70 },
	},
	BulletHitDirtStoneB = {
		{ Id = "rbxassetid://101623298415598", Seek = 0.00, Gain = 0.94 },
		{ Id = "rbxassetid://97637540441148", Seek = 0.00, Gain = 0.94 },
		{ Id = "rbxassetid://86997358284877", Seek = 0.00, Gain = 0.94 },
		{ Id = "rbxassetid://97880820069349", Seek = 0.00, Gain = 0.94 },
	},
	BulletDirtCrispA = {
		{ Id = "rbxassetid://77588763418754", Seek = 0.00, Gain = 0.81 },
		{ Id = "rbxassetid://120399284776327", Seek = 0.00, Gain = 0.81 },
		{ Id = "rbxassetid://91408838482340", Seek = 0.00, Gain = 0.81 },
		{ Id = "rbxassetid://93317916827854", Seek = 0.00, Gain = 0.81 },
	},
	BulletDirtCrispB = {
		{ Id = "rbxassetid://137277007061481", Seek = 0.00, Gain = 0.79 },
		{ Id = "rbxassetid://94977155722266", Seek = 0.00, Gain = 0.79 },
		{ Id = "rbxassetid://111447117042435", Seek = 0.00, Gain = 0.79 },
		{ Id = "rbxassetid://93032816591017", Seek = 0.00, Gain = 0.79 },
	},
	BulletHitPlaster = {
		{ Id = "rbxassetid://135548912066148", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://93103418055633", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://133873184323879", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://105307891006971", Seek = 0.00, Gain = 1.60 },
	},
	BulletHitWood = {
		{ Id = "rbxassetid://97607414177111", Seek = 0.00, Gain = 0.61 },
		{ Id = "rbxassetid://114446034262932", Seek = 0.00, Gain = 0.61 },
		{ Id = "rbxassetid://77491232400542", Seek = 0.00, Gain = 0.61 },
		{ Id = "rbxassetid://137555684444344", Seek = 0.00, Gain = 0.61 },
	},
	BulletWoodSnap = {
		{ Id = "rbxassetid://126007572630753", Seek = 0.00, Gain = 0.89 },
		{ Id = "rbxassetid://134021748972811", Seek = 0.00, Gain = 0.89 },
		{ Id = "rbxassetid://73548894523350", Seek = 0.00, Gain = 0.89 },
		{ Id = "rbxassetid://70664943584914", Seek = 0.00, Gain = 0.89 },
	},
	HitTorsoRibcage = {
		{ Id = "rbxassetid://98626615561590", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://120330418680756", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://126334296116516", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://118689911499782", Seek = 0.00, Gain = 1.60 },
	},
	HitTorsoGutA = {
		{ Id = "rbxassetid://138992617818759", Seek = 0.00, Gain = 1.08 },
		{ Id = "rbxassetid://78926184531341", Seek = 0.00, Gain = 1.08 },
		{ Id = "rbxassetid://106029524037651", Seek = 0.00, Gain = 1.08 },
		{ Id = "rbxassetid://103977307495020", Seek = 0.00, Gain = 1.08 },
	},
	HitTorsoGutB = {
		{ Id = "rbxassetid://80836177713257", Seek = 0.00, Gain = 0.71 },
		{ Id = "rbxassetid://138950088783015", Seek = 0.00, Gain = 0.71 },
		{ Id = "rbxassetid://135154642532416", Seek = 0.00, Gain = 0.71 },
		{ Id = "rbxassetid://87301749370173", Seek = 0.00, Gain = 0.71 },
	},
	HitTorsoForceful = {
		{ Id = "rbxassetid://100466111195233", Seek = 0.00, Gain = 0.77 },
		{ Id = "rbxassetid://101581353578552", Seek = 0.00, Gain = 0.77 },
		{ Id = "rbxassetid://102224144904811", Seek = 0.00, Gain = 0.77 },
	},
	HitLimbNarrowA = {
		{ Id = "rbxassetid://139631916473478", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://71553705541126", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://137915315582956", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://122157513317088", Seek = 0.00, Gain = 1.60 },
	},
	HitLimbNarrowB = {
		{ Id = "rbxassetid://112655934596763", Seek = 0.00, Gain = 1.25 },
		{ Id = "rbxassetid://135954368584755", Seek = 0.00, Gain = 1.25 },
		{ Id = "rbxassetid://77993457005796", Seek = 0.00, Gain = 1.25 },
		{ Id = "rbxassetid://120890292543045", Seek = 0.00, Gain = 1.25 },
	},
	HitLimbMetalFlesh = {
		{ Id = "rbxassetid://79749700541723", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://101455377346234", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://128222541901623", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://73440136946585", Seek = 0.00, Gain = 0.54 },
	},
	ShotgunConcussSubA = {
		{ Id = "rbxassetid://101645838822086", Seek = 0.00, Gain = 0.70 },
		{ Id = "rbxassetid://112456519009971", Seek = 0.00, Gain = 0.70 },
		{ Id = "rbxassetid://126652120254575", Seek = 0.00, Gain = 0.70 },
		{ Id = "rbxassetid://120575430625423", Seek = 0.00, Gain = 0.70 },
	},
	ShotgunConcussSubB = {
		{ Id = "rbxassetid://102951007318255", Seek = 0.00, Gain = 1.06 },
		{ Id = "rbxassetid://104823900753909", Seek = 0.00, Gain = 1.06 },
		{ Id = "rbxassetid://87702929376983", Seek = 0.00, Gain = 1.06 },
		{ Id = "rbxassetid://99960888085112", Seek = 0.00, Gain = 1.06 },
	},
	ShotgunGoreBurst = {
		{ Id = "rbxassetid://92626241747727", Seek = 0.00, Gain = 0.74 },
		{ Id = "rbxassetid://122693920065863", Seek = 0.00, Gain = 0.74 },
		{ Id = "rbxassetid://119017189639200", Seek = 0.00, Gain = 0.74 },
		{ Id = "rbxassetid://78560839306758", Seek = 0.00, Gain = 0.74 },
	},
	ShotgunDebrisBlast = {
		{ Id = "rbxassetid://131384017605473", Seek = 0.00, Gain = 1.18 },
		{ Id = "rbxassetid://117471389171322", Seek = 0.00, Gain = 1.18 },
		{ Id = "rbxassetid://119223806075782", Seek = 0.00, Gain = 1.18 },
		{ Id = "rbxassetid://107099791130239", Seek = 0.00, Gain = 1.18 },
	},
	MonsterFocusScan = {
		{ Id = "rbxassetid://127542490800297", Seek = 0.00, Gain = 1.04 },
		{ Id = "rbxassetid://107418201755328", Seek = 0.00, Gain = 1.04 },
	},
	FocusPing = {
		{ Id = "rbxassetid://95359695688139", Seek = 0.00, Gain = 0.88 },
		{ Id = "rbxassetid://113877243216032", Seek = 0.00, Gain = 0.88 },
		{ Id = "rbxassetid://108631261087044", Seek = 0.00, Gain = 0.88 },
		{ Id = "rbxassetid://139022812087569", Seek = 0.00, Gain = 0.88 },
	},
	FocusScanSwell = {
		{ Id = "rbxassetid://109316978309752", Seek = 0.00, Gain = 0.80 },
		{ Id = "rbxassetid://118062102426792", Seek = 0.00, Gain = 0.80 },
		{ Id = "rbxassetid://106297408013134", Seek = 0.00, Gain = 0.80 },
		{ Id = "rbxassetid://128927862518800", Seek = 0.00, Gain = 0.80 },
	},
	MonsterFocusWhoosh = {
		{ Id = "rbxassetid://98190230842356", Seek = 0.00, Gain = 0.35 },
		{ Id = "rbxassetid://119505443265025", Seek = 0.00, Gain = 0.35 },
		{ Id = "rbxassetid://134008789763183", Seek = 0.00, Gain = 0.35 },
		{ Id = "rbxassetid://104737116573314", Seek = 0.00, Gain = 0.35 },
	},
	MonsterDodgeFlash = {
		{ Id = "rbxassetid://105956374567301", Seek = 0.00, Gain = 0.44 },
		{ Id = "rbxassetid://137041797496407", Seek = 0.00, Gain = 0.44 },
		{ Id = "rbxassetid://111101752228933", Seek = 0.00, Gain = 0.44 },
		{ Id = "rbxassetid://116340226477991", Seek = 0.00, Gain = 0.44 },
	},
	MonsterPerfectDodge = {
		{ Id = "rbxassetid://136120243245254", Seek = 0.00, Gain = 1.14 },
		{ Id = "rbxassetid://132569870916220", Seek = 0.00, Gain = 1.14 },
		{ Id = "rbxassetid://113501100683518", Seek = 0.00, Gain = 1.14 },
		{ Id = "rbxassetid://71892132152497", Seek = 0.00, Gain = 1.14 },
	},
	MonsterWeaponArmClunk = {
		{ Id = "rbxassetid://125516521108216", Seek = 0.00, Gain = 0.62 },
		{ Id = "rbxassetid://74537479193993", Seek = 0.00, Gain = 0.62 },
		{ Id = "rbxassetid://84212399426386", Seek = 0.00, Gain = 0.62 },
		{ Id = "rbxassetid://107489565370913", Seek = 0.00, Gain = 0.62 },
	},
	MonsterDeflect = {
		{ Id = "rbxassetid://85447381619028", Seek = 0.00, Gain = 0.48 },
		{ Id = "rbxassetid://112468455941627", Seek = 0.00, Gain = 0.48 },
		{ Id = "rbxassetid://133900230772243", Seek = 0.00, Gain = 0.48 },
		{ Id = "rbxassetid://126171302629250", Seek = 0.00, Gain = 0.48 },
	},
	MonsterBodyHit = {
		{ Id = "rbxassetid://103049211929738", Seek = 0.00, Gain = 1.48 },
		{ Id = "rbxassetid://137303121366007", Seek = 0.00, Gain = 1.48 },
		{ Id = "rbxassetid://130956106164152", Seek = 0.00, Gain = 1.48 },
		{ Id = "rbxassetid://131788971280333", Seek = 0.00, Gain = 1.48 },
	},
	MonsterPartTear = {
		{ Id = "rbxassetid://140548684816305", Seek = 0.00, Gain = 1.09 },
		{ Id = "rbxassetid://79598401554680", Seek = 0.00, Gain = 1.09 },
		{ Id = "rbxassetid://111545249139577", Seek = 0.00, Gain = 1.09 },
		{ Id = "rbxassetid://117552558089587", Seek = 0.00, Gain = 1.09 },
	},
	MonsterPartTearHeavy = {
		{ Id = "rbxassetid://81955476481962", Seek = 0.00, Gain = 1.19 },
		{ Id = "rbxassetid://97251870322348", Seek = 0.00, Gain = 1.19 },
		{ Id = "rbxassetid://131064054762678", Seek = 0.00, Gain = 1.19 },
		{ Id = "rbxassetid://112566898242490", Seek = 0.00, Gain = 1.19 },
	},
	MonsterWeakpointCrit = {
		{ Id = "rbxassetid://83634396069552", Seek = 0.00, Gain = 0.80 },
		{ Id = "rbxassetid://125824982013376", Seek = 0.00, Gain = 0.80 },
		{ Id = "rbxassetid://110972560523070", Seek = 0.00, Gain = 0.80 },
		{ Id = "rbxassetid://134200018219021", Seek = 0.00, Gain = 0.80 },
	},
	MonsterAcidDetonate = {
		{ Id = "rbxassetid://100541933104028", Seek = 0.00, Gain = 0.70 },
		{ Id = "rbxassetid://115439112066022", Seek = 0.00, Gain = 0.70 },
		{ Id = "rbxassetid://120784515569037", Seek = 0.00, Gain = 0.70 },
		{ Id = "rbxassetid://136720008291484", Seek = 0.00, Gain = 0.70 },
	},
	MonsterAcidSpit = {
		{ Id = "rbxassetid://136418615755641", Seek = 0.00, Gain = 0.78 },
		{ Id = "rbxassetid://110710129868054", Seek = 0.00, Gain = 0.78 },
		{ Id = "rbxassetid://124288415565682", Seek = 0.00, Gain = 0.78 },
		{ Id = "rbxassetid://107059717965461", Seek = 0.00, Gain = 0.78 },
	},
	MonsterAcidSplash = {
		{ Id = "rbxassetid://129805105731944", Seek = 0.00, Gain = 1.42 },
		{ Id = "rbxassetid://92782225227545", Seek = 0.00, Gain = 1.42 },
		{ Id = "rbxassetid://91743777320703", Seek = 0.00, Gain = 1.42 },
		{ Id = "rbxassetid://120958039331230", Seek = 0.00, Gain = 1.42 },
	},
	MonsterLegCripple = {
		{ Id = "rbxassetid://94465307965412", Seek = 0.00, Gain = 0.73 },
		{ Id = "rbxassetid://72290086783529", Seek = 0.00, Gain = 0.73 },
		{ Id = "rbxassetid://113578566214129", Seek = 0.00, Gain = 0.73 },
		{ Id = "rbxassetid://135450280187250", Seek = 0.00, Gain = 0.73 },
	},
	MonsterCarve = {
		{ Id = "rbxassetid://105926956739872", Seek = 0.00, Gain = 0.30 },
		{ Id = "rbxassetid://126933332027387", Seek = 0.00, Gain = 0.30 },
		{ Id = "rbxassetid://140259490569498", Seek = 0.00, Gain = 0.30 },
		{ Id = "rbxassetid://85469290617936", Seek = 0.00, Gain = 0.30 },
	},
	StalkerHoundRoar = {
		{ Id = "rbxassetid://109800074058258", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://103931401089851", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://99152349386098", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://115686227750614", Seek = 0.00, Gain = 1.00 },
	},
	StalkerHoundAttack = {
		{ Id = "rbxassetid://85453995403017", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://97356371227574", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://101731509141734", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://133573725607794", Seek = 0.00, Gain = 1.00 },
	},
	StalkerHoundCharge = {
		{ Id = "rbxassetid://139847977432912", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://83276221041501", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://127093440830080", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://81866485854233", Seek = 0.00, Gain = 1.00 },
	},
	StalkerHoundSpit = {
		{ Id = "rbxassetid://110837858218083", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://108859058605354", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://129582055544083", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://116601466814896", Seek = 0.00, Gain = 1.00 },
	},
	StalkerHoundStrike = {
		{ Id = "rbxassetid://105746466781425", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://104790219461092", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://136099972978609", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://111266401156242", Seek = 0.00, Gain = 1.00 },
	},
	StalkerHoundHurt = {
		{ Id = "rbxassetid://137555064337928", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://134605540463938", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://80560230114121", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://139447878519874", Seek = 0.00, Gain = 1.00 },
	},
	StalkerHoundDeath = {
		{ Id = "rbxassetid://139866580741155", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://130707520301473", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://89467117490158", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://127471241503276", Seek = 0.00, Gain = 1.00 },
	},
	StalkerHoundIdle = {
		{ Id = "rbxassetid://74208838033935", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://71618775415929", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://98709102684007", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://79402171692630", Seek = 0.00, Gain = 1.00 },
	},
	StalkerHoundStep = {
		{ Id = "rbxassetid://111741001937937", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://112075886281158", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://125174193714434", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://113996835752223", Seek = 0.00, Gain = 1.00 },
	},
	NocturnalAlphaHoundRoar = {
		{ Id = "rbxassetid://112314447939824", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://87052014928938", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://123007694381914", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://99467410908046", Seek = 0.00, Gain = 1.00 },
	},
	NocturnalAlphaHoundAttack = {
		{ Id = "rbxassetid://126087779996605", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://120000307787189", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://123060999491433", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://132389947641837", Seek = 0.00, Gain = 1.00 },
	},
	NocturnalAlphaHoundCharge = {
		{ Id = "rbxassetid://82923143880544", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://70913088488866", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://108954699138221", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://81424720752389", Seek = 0.00, Gain = 1.00 },
	},
	NocturnalAlphaHoundSpit = {
		{ Id = "rbxassetid://89178374023899", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://76909996593185", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://85554853195359", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://133927021487509", Seek = 0.00, Gain = 1.00 },
	},
	NocturnalAlphaHoundStrike = {
		{ Id = "rbxassetid://77796007506830", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://101201355082872", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://139522669693241", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://95602316832488", Seek = 0.00, Gain = 1.00 },
	},
	NocturnalAlphaHoundHurt = {
		{ Id = "rbxassetid://113265943560256", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://92619790438946", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://111157088573553", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://115709959657977", Seek = 0.00, Gain = 1.00 },
	},
	NocturnalAlphaHoundDeath = {
		{ Id = "rbxassetid://111781152071352", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://125132989512620", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://93644629810571", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://100349899965888", Seek = 0.00, Gain = 1.00 },
	},
	NocturnalAlphaHoundIdle = {
		{ Id = "rbxassetid://76300769179755", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://72787200938719", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://95263313781515", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://114417684414045", Seek = 0.00, Gain = 1.00 },
	},
	NocturnalAlphaHoundStep = {
		{ Id = "rbxassetid://123191897832299", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://130169124134537", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://110138683716755", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://93716393198760", Seek = 0.00, Gain = 1.00 },
	},
	RukoLurkerRoar = {
		{ Id = "rbxassetid://79510869020273", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://73873954492116", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://76794953714682", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://111404508785640", Seek = 0.00, Gain = 1.00 },
	},
	RukoLurkerAttack = {
		{ Id = "rbxassetid://133495550278163", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://72252045778863", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://96891907464657", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://124436625689170", Seek = 0.00, Gain = 1.00 },
	},
	RukoLurkerCharge = {
		{ Id = "rbxassetid://118984638782583", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://104049957004987", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://85204508332731", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://119503947418526", Seek = 0.00, Gain = 1.00 },
	},
	RukoLurkerSpit = {
		{ Id = "rbxassetid://72701108590873", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://85927759697638", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://88673733293003", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://78439120141065", Seek = 0.00, Gain = 1.00 },
	},
	RukoLurkerStrike = {
		{ Id = "rbxassetid://116114765881915", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://101511367069762", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://128262869802529", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://109706141627548", Seek = 0.00, Gain = 1.00 },
	},
	RukoLurkerHurt = {
		{ Id = "rbxassetid://124628316122236", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://130815089458060", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://81797864076264", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://117395824874863", Seek = 0.00, Gain = 1.00 },
	},
	RukoLurkerDeath = {
		{ Id = "rbxassetid://74332842461167", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://95496042927240", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://78109507672731", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://130842847704167", Seek = 0.00, Gain = 1.00 },
	},
	RukoLurkerIdle = {
		{ Id = "rbxassetid://132765019576498", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://117866832813107", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://137428585896045", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://113897400139665", Seek = 0.00, Gain = 1.00 },
	},
	RukoLurkerStep = {
		{ Id = "rbxassetid://120643158970393", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://122445597912876", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://73010023462700", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://93498274790219", Seek = 0.00, Gain = 1.00 },
	},
	ArmoredBehemothRoar = {
		{ Id = "rbxassetid://101595076396482", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://80621645442320", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://120549122576034", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://124062408593444", Seek = 0.00, Gain = 1.00 },
	},
	ArmoredBehemothAttack = {
		{ Id = "rbxassetid://124115674184099", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://95267836047627", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://139389287392003", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://139654683055076", Seek = 0.00, Gain = 1.00 },
	},
	ArmoredBehemothCharge = {
		{ Id = "rbxassetid://125751696899570", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://85188925062341", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://125552138901399", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://93233133097685", Seek = 0.00, Gain = 1.00 },
	},
	ArmoredBehemothSpit = {
		{ Id = "rbxassetid://126340429660160", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://77985284282906", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://120186350319853", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://110555559812529", Seek = 0.00, Gain = 1.00 },
	},
	ArmoredBehemothStrike = {
		{ Id = "rbxassetid://92659434656085", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://129205769148807", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://104019308914247", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://135466901113658", Seek = 0.00, Gain = 1.00 },
	},
	ArmoredBehemothHurt = {
		{ Id = "rbxassetid://70612225875100", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://139716583844044", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://101344890517461", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://94128632487521", Seek = 0.00, Gain = 1.00 },
	},
	ArmoredBehemothDeath = {
		{ Id = "rbxassetid://73885031779705", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://122661662294658", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://101159049134674", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://137188559818670", Seek = 0.00, Gain = 1.00 },
	},
	ArmoredBehemothIdle = {
		{ Id = "rbxassetid://92969371626623", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://82099332489139", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://102032592235618", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://136269270404183", Seek = 0.00, Gain = 1.00 },
	},
	ArmoredBehemothStep = {
		{ Id = "rbxassetid://112970117090826", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://78644926956403", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://117425965576464", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://131832011713170", Seek = 0.00, Gain = 1.00 },
	},
	CiliwungCrawlerRoar = {
		{ Id = "rbxassetid://126196774653995", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://114715133416059", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://71898540722267", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://83452411108364", Seek = 0.00, Gain = 1.00 },
	},
	CiliwungCrawlerAttack = {
		{ Id = "rbxassetid://103140052630117", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://129871688402020", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://128213880714384", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://118493449245518", Seek = 0.00, Gain = 1.00 },
	},
	CiliwungCrawlerCharge = {
		{ Id = "rbxassetid://70997008222816", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://126819268041061", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://115342949998496", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://88412038468858", Seek = 0.00, Gain = 1.00 },
	},
	CiliwungCrawlerSpit = {
		{ Id = "rbxassetid://139630207235953", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://135576682246544", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://125227757086539", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://124376578828968", Seek = 0.00, Gain = 1.00 },
	},
	CiliwungCrawlerStrike = {
		{ Id = "rbxassetid://93317455153678", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://131437429895548", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://85444442194043", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://137155482830752", Seek = 0.00, Gain = 1.00 },
	},
	CiliwungCrawlerHurt = {
		{ Id = "rbxassetid://124706030960089", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://96571876656279", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://83122846644025", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://80204945827890", Seek = 0.00, Gain = 1.00 },
	},
	CiliwungCrawlerDeath = {
		{ Id = "rbxassetid://130437430506076", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://95460484704356", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://70767313242293", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://85533845531044", Seek = 0.00, Gain = 1.00 },
	},
	CiliwungCrawlerIdle = {
		{ Id = "rbxassetid://127261081881650", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://124574456924246", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://88418794736291", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://88876532450114", Seek = 0.00, Gain = 1.00 },
	},
	CiliwungCrawlerStep = {
		{ Id = "rbxassetid://92317814405600", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://73218648464915", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://73881427280853", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://133243529448844", Seek = 0.00, Gain = 1.00 },
	},
	WendigoWalkerRoar = {
		{ Id = "rbxassetid://71301327302836", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://78412647370789", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://139805424668535", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://82126422967495", Seek = 0.00, Gain = 1.00 },
	},
	WendigoWalkerAttack = {
		{ Id = "rbxassetid://93641279551200", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://118092954122789", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://136029814056085", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://72322698928224", Seek = 0.00, Gain = 1.00 },
	},
	WendigoWalkerCharge = {
		{ Id = "rbxassetid://97756324417791", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://85502733239341", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://115118392145555", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://138070608091310", Seek = 0.00, Gain = 1.00 },
	},
	WendigoWalkerSpit = {
		{ Id = "rbxassetid://117585600503215", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://120045157600353", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://76113800340332", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://121128156506215", Seek = 0.00, Gain = 1.00 },
	},
	WendigoWalkerStrike = {
		{ Id = "rbxassetid://96200035344334", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://126674874820607", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://105323784055558", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://110168779791988", Seek = 0.00, Gain = 1.00 },
	},
	WendigoWalkerHurt = {
		{ Id = "rbxassetid://94140502818800", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://119631177167235", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://97278040765098", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://83834017624364", Seek = 0.00, Gain = 1.00 },
	},
	WendigoWalkerDeath = {
		{ Id = "rbxassetid://77004646370858", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://118897418796581", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://105213257835354", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://77809001039149", Seek = 0.00, Gain = 1.00 },
	},
	WendigoWalkerIdle = {
		{ Id = "rbxassetid://115043410491926", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://80088053452414", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://104276517626127", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://77282710723875", Seek = 0.00, Gain = 1.00 },
	},
	WendigoWalkerStep = {
		{ Id = "rbxassetid://108285684596418", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://117121631338757", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://133552804017452", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://71873092762380", Seek = 0.00, Gain = 1.00 },
	},
	CinderGoliathRoar = {
		{ Id = "rbxassetid://83841104492492", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://89341404482253", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://83406104736453", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://139316598094330", Seek = 0.00, Gain = 1.00 },
	},
	CinderGoliathAttack = {
		{ Id = "rbxassetid://139422878426657", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://85769288764991", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://121977839057065", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://74127297509463", Seek = 0.00, Gain = 1.00 },
	},
	CinderGoliathCharge = {
		{ Id = "rbxassetid://89572603659791", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://129175286876730", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://86433411679855", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://137170265998071", Seek = 0.00, Gain = 1.00 },
	},
	CinderGoliathSpit = {
		{ Id = "rbxassetid://87449130217772", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://139915292794747", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://126495152112281", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://75507704638403", Seek = 0.00, Gain = 1.00 },
	},
	CinderGoliathStrike = {
		{ Id = "rbxassetid://73103130194648", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://73635376751241", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://116913866727461", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://83320213540605", Seek = 0.00, Gain = 1.00 },
	},
	CinderGoliathHurt = {
		{ Id = "rbxassetid://110938806906227", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://88614149087983", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://88177139212068", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://96674648584065", Seek = 0.00, Gain = 1.00 },
	},
	CinderGoliathDeath = {
		{ Id = "rbxassetid://75650148904201", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://70593235637627", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://107890106260964", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://132861018563276", Seek = 0.00, Gain = 1.00 },
	},
	CinderGoliathIdle = {
		{ Id = "rbxassetid://122609710367187", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://122181996097124", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://136649125798285", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://91341410630282", Seek = 0.00, Gain = 1.00 },
	},
	CinderGoliathStep = {
		{ Id = "rbxassetid://118832402209881", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://99269126924653", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://108262078214754", Seek = 0.00, Gain = 1.00 },
		{ Id = "rbxassetid://134154095844136", Seek = 0.00, Gain = 1.00 },
	},
	HoundBiteSnap = {
		{ Id = "rbxassetid://92450975936193", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://125750128911935", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://72951119930768", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://99574121765772", Seek = 0.00, Gain = 1.60 },
	},
	BehemothGroundSlam = {
		{ Id = "rbxassetid://91831758052805", Seek = 0.00, Gain = 1.35 },
		{ Id = "rbxassetid://83476464199410", Seek = 0.00, Gain = 1.35 },
		{ Id = "rbxassetid://108953214399556", Seek = 0.00, Gain = 1.35 },
		{ Id = "rbxassetid://78500666701041", Seek = 0.00, Gain = 1.35 },
	},
	MedGauzeTearA = {
		{ Id = "rbxassetid://70377041139659", Seek = 0.00, Gain = 0.42 },
		{ Id = "rbxassetid://93219260973843", Seek = 0.00, Gain = 0.42 },
		{ Id = "rbxassetid://99257615685434", Seek = 0.00, Gain = 0.42 },
		{ Id = "rbxassetid://88580819531959", Seek = 0.00, Gain = 0.42 },
	},
	MedGauzeTearB = {
		{ Id = "rbxassetid://100633874106626", Seek = 0.00, Gain = 0.67 },
		{ Id = "rbxassetid://107883734905124", Seek = 0.00, Gain = 0.67 },
		{ Id = "rbxassetid://73317411152067", Seek = 0.00, Gain = 0.67 },
		{ Id = "rbxassetid://120959563857531", Seek = 0.00, Gain = 0.67 },
	},
	MedClothCinch = {
		{ Id = "rbxassetid://122659565524780", Seek = 0.00, Gain = 0.52 },
		{ Id = "rbxassetid://106104176092306", Seek = 0.00, Gain = 0.52 },
		{ Id = "rbxassetid://110199370895081", Seek = 0.00, Gain = 0.52 },
		{ Id = "rbxassetid://138632439587455", Seek = 0.00, Gain = 0.52 },
	},
	MedVelcroStrapA = {
		{ Id = "rbxassetid://83587218324797", Seek = 0.00, Gain = 0.42 },
		{ Id = "rbxassetid://112947423908182", Seek = 0.00, Gain = 0.42 },
		{ Id = "rbxassetid://83962952054214", Seek = 0.00, Gain = 0.42 },
		{ Id = "rbxassetid://103539784202707", Seek = 0.00, Gain = 0.42 },
	},
	MedVelcroStrapB = {
		{ Id = "rbxassetid://129296325889617", Seek = 0.00, Gain = 0.43 },
		{ Id = "rbxassetid://127850088935768", Seek = 0.00, Gain = 0.43 },
		{ Id = "rbxassetid://106736147533836", Seek = 0.00, Gain = 0.43 },
		{ Id = "rbxassetid://128815144662071", Seek = 0.00, Gain = 0.43 },
	},
	MedSplintWood = {
		{ Id = "rbxassetid://122039754385390", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://85577586517391", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://83921795948982", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://79901579821246", Seek = 0.00, Gain = 0.54 },
	},
	MedCaseLatch = {
		{ Id = "rbxassetid://115996091960809", Seek = 0.00, Gain = 0.41 },
		{ Id = "rbxassetid://78577322194233", Seek = 0.00, Gain = 0.41 },
		{ Id = "rbxassetid://76715004836135", Seek = 0.00, Gain = 0.41 },
		{ Id = "rbxassetid://95343787070256", Seek = 0.00, Gain = 0.41 },
	},
	MedZipperFast = {
		{ Id = "rbxassetid://98773306721401", Seek = 0.00, Gain = 0.73 },
		{ Id = "rbxassetid://136219986641300", Seek = 0.00, Gain = 0.73 },
		{ Id = "rbxassetid://95020620395714", Seek = 0.00, Gain = 0.73 },
		{ Id = "rbxassetid://100268429774148", Seek = 0.00, Gain = 0.73 },
	},
	MedAutoinjectStim = {
		{ Id = "rbxassetid://103198512921372", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://97072485074871", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://96213262894966", Seek = 0.00, Gain = 1.60 },
	},
	MedAirBurstShort = {
		{ Id = "rbxassetid://126931838998970", Seek = 0.00, Gain = 0.46 },
		{ Id = "rbxassetid://114624490158873", Seek = 0.00, Gain = 0.46 },
		{ Id = "rbxassetid://104814299011396", Seek = 0.00, Gain = 0.46 },
	},
	MedSurgicalStapler = {
		{ Id = "rbxassetid://75916991882506", Seek = 0.00, Gain = 0.97 },
		{ Id = "rbxassetid://126309441199891", Seek = 0.00, Gain = 0.97 },
		{ Id = "rbxassetid://82803001592959", Seek = 0.00, Gain = 0.97 },
		{ Id = "rbxassetid://122603608031450", Seek = 0.00, Gain = 0.97 },
	},
	MedPneumaticSnap = {
		{ Id = "rbxassetid://134361460017116", Seek = 0.00, Gain = 0.99 },
		{ Id = "rbxassetid://84165413925187", Seek = 0.00, Gain = 0.99 },
		{ Id = "rbxassetid://91812350587475", Seek = 0.00, Gain = 0.99 },
		{ Id = "rbxassetid://111350113331338", Seek = 0.00, Gain = 0.99 },
	},
	TraumaBoneFracture = {
		{ Id = "rbxassetid://87554986673056", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://108452017977465", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://118963818025981", Seek = 0.00, Gain = 1.60 },
		{ Id = "rbxassetid://127654678291095", Seek = 0.00, Gain = 1.60 },
	},
	TraumaCartilageRip = {
		{ Id = "rbxassetid://75668672898395", Seek = 0.00, Gain = 0.39 },
		{ Id = "rbxassetid://118621350644306", Seek = 0.00, Gain = 0.39 },
		{ Id = "rbxassetid://104577637977222", Seek = 0.00, Gain = 0.39 },
		{ Id = "rbxassetid://125172271684375", Seek = 0.00, Gain = 0.39 },
	},
	FoleySatchelRummageA = {
		{ Id = "rbxassetid://119159536582609", Seek = 0.00, Gain = 1.04 },
		{ Id = "rbxassetid://88252320049048", Seek = 0.00, Gain = 1.04 },
		{ Id = "rbxassetid://115832172265264", Seek = 0.00, Gain = 1.04 },
		{ Id = "rbxassetid://132437919533579", Seek = 0.00, Gain = 1.04 },
	},
	FoleySatchelRummageB = {
		{ Id = "rbxassetid://98299440521897", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://76320710133831", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://139517783635010", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://79008318114688", Seek = 0.00, Gain = 0.54 },
	},
	FoleyCoinsPouch = {
		{ Id = "rbxassetid://125184980117540", Seek = 0.00, Gain = 0.30 },
		{ Id = "rbxassetid://140282922207682", Seek = 0.00, Gain = 0.30 },
		{ Id = "rbxassetid://128801143114892", Seek = 0.00, Gain = 0.30 },
		{ Id = "rbxassetid://92721797898227", Seek = 0.00, Gain = 0.30 },
	},
	FoleyChainRattle = {
		{ Id = "rbxassetid://123534606488472", Seek = 0.00, Gain = 0.33 },
		{ Id = "rbxassetid://95390142169360", Seek = 0.00, Gain = 0.33 },
		{ Id = "rbxassetid://95409630175818", Seek = 0.00, Gain = 0.33 },
		{ Id = "rbxassetid://79202250639830", Seek = 0.00, Gain = 0.33 },
	},
	FoleyGearBuckles = {
		{ Id = "rbxassetid://104511122962988", Seek = 0.00, Gain = 0.57 },
		{ Id = "rbxassetid://106446921035820", Seek = 0.00, Gain = 0.57 },
		{ Id = "rbxassetid://77692007749085", Seek = 0.00, Gain = 0.57 },
		{ Id = "rbxassetid://111903401320053", Seek = 0.00, Gain = 0.57 },
	},
	LootScrapDropA = {
		{ Id = "rbxassetid://106509864949959", Seek = 0.00, Gain = 1.19 },
		{ Id = "rbxassetid://118579654800800", Seek = 0.00, Gain = 1.19 },
		{ Id = "rbxassetid://106513669070594", Seek = 0.00, Gain = 1.19 },
		{ Id = "rbxassetid://88958733147413", Seek = 0.00, Gain = 1.19 },
	},
	LootScrapDropB = {
		{ Id = "rbxassetid://101735880774889", Seek = 0.00, Gain = 1.31 },
		{ Id = "rbxassetid://105318552315284", Seek = 0.00, Gain = 1.31 },
		{ Id = "rbxassetid://102759610523241", Seek = 0.00, Gain = 1.31 },
		{ Id = "rbxassetid://127426521153994", Seek = 0.00, Gain = 1.31 },
	},
	LootScrapGrab = {
		{ Id = "rbxassetid://128477622914581", Seek = 0.00, Gain = 0.82 },
		{ Id = "rbxassetid://88273636778123", Seek = 0.00, Gain = 0.82 },
		{ Id = "rbxassetid://99217572609825", Seek = 0.00, Gain = 0.82 },
		{ Id = "rbxassetid://118402939505165", Seek = 0.00, Gain = 0.82 },
	},
	ImpactLow = {
		{ Id = "rbxassetid://119701493797850", Seek = 0.00, Gain = 0.56 },
		{ Id = "rbxassetid://95852143794450", Seek = 0.00, Gain = 0.56 },
		{ Id = "rbxassetid://106156485812240", Seek = 0.00, Gain = 0.56 },
		{ Id = "rbxassetid://136131369012727", Seek = 0.00, Gain = 0.56 },
	},
	UiClick = {
		{ Id = "rbxassetid://120907727130579", Seek = 0.00, Gain = 0.63 },
		{ Id = "rbxassetid://84546614061300", Seek = 0.00, Gain = 0.63 },
		{ Id = "rbxassetid://97618087890276", Seek = 0.00, Gain = 0.63 },
		{ Id = "rbxassetid://76285457160180", Seek = 0.00, Gain = 0.63 },
	},
	ThrowableBeacon = {
		{ Id = "rbxassetid://133683569313347", Seek = 0.00, Gain = 1.02 },
		{ Id = "rbxassetid://81548478996672", Seek = 0.00, Gain = 1.02 },
		{ Id = "rbxassetid://111033028126987", Seek = 0.00, Gain = 1.02 },
		{ Id = "rbxassetid://86303541568568", Seek = 0.00, Gain = 1.02 },
	},
	GlassShatter = {
		{ Id = "rbxassetid://91900405071302", Seek = 0.00, Gain = 1.04 },
		{ Id = "rbxassetid://73759574818459", Seek = 0.00, Gain = 1.04 },
		{ Id = "rbxassetid://109739018079584", Seek = 0.00, Gain = 1.04 },
		{ Id = "rbxassetid://127883223970241", Seek = 0.00, Gain = 1.04 },
	},
	AcidSizzle = {
		{ Id = "rbxassetid://71646700024486", Seek = 0.00, Gain = 0.49 },
		{ Id = "rbxassetid://121557696477169", Seek = 0.00, Gain = 0.49 },
	},
	ShockBurst = {
		{ Id = "rbxassetid://138487353353887", Seek = 0.00, Gain = 1.11 },
		{ Id = "rbxassetid://81695858410435", Seek = 0.00, Gain = 1.11 },
		{ Id = "rbxassetid://74211646763250", Seek = 0.00, Gain = 1.11 },
		{ Id = "rbxassetid://132251345194295", Seek = 0.00, Gain = 1.11 },
	},
	ShockTail = {
		{ Id = "rbxassetid://103692760574762", Seek = 0.00, Gain = 0.69 },
		{ Id = "rbxassetid://73131535414599", Seek = 0.00, Gain = 0.69 },
		{ Id = "rbxassetid://81380614299109", Seek = 0.00, Gain = 0.69 },
		{ Id = "rbxassetid://115466132519299", Seek = 0.00, Gain = 0.69 },
	},
	BlastBody = {
		{ Id = "rbxassetid://96815645602647", Seek = 0.00, Gain = 1.07 },
		{ Id = "rbxassetid://84665300231493", Seek = 0.00, Gain = 1.07 },
		{ Id = "rbxassetid://79116989109521", Seek = 0.00, Gain = 1.07 },
		{ Id = "rbxassetid://78455693032965", Seek = 0.00, Gain = 1.07 },
	},
	StepConcrete = {
		{ Id = "rbxassetid://122653774385903", Seek = 0.00, Gain = 0.55 },
		{ Id = "rbxassetid://117166523391287", Seek = 0.00, Gain = 0.55 },
		{ Id = "rbxassetid://122164594410534", Seek = 0.00, Gain = 0.55 },
		{ Id = "rbxassetid://95654815803510", Seek = 0.00, Gain = 0.55 },
	},
	StepGravel = {
		{ Id = "rbxassetid://115825564469541", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://94350091078867", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://118184949494548", Seek = 0.00, Gain = 0.54 },
		{ Id = "rbxassetid://133101679364028", Seek = 0.00, Gain = 0.54 },
	},
	StepFoliage = {
		{ Id = "rbxassetid://92205527103737", Seek = 0.00, Gain = 0.56 },
		{ Id = "rbxassetid://96056102377796", Seek = 0.00, Gain = 0.56 },
		{ Id = "rbxassetid://92049631002144", Seek = 0.00, Gain = 0.56 },
		{ Id = "rbxassetid://92442670341504", Seek = 0.00, Gain = 0.56 },
	},
	StepSand = {
		{ Id = "rbxassetid://118617513133993", Seek = 0.00, Gain = 0.39 },
		{ Id = "rbxassetid://98873519930790", Seek = 0.00, Gain = 0.39 },
		{ Id = "rbxassetid://92258742653009", Seek = 0.00, Gain = 0.39 },
		{ Id = "rbxassetid://84871248535464", Seek = 0.00, Gain = 0.39 },
	},
	StepWood = {
		{ Id = "rbxassetid://78842658662977", Seek = 0.00, Gain = 0.78 },
		{ Id = "rbxassetid://114005912335799", Seek = 0.00, Gain = 0.78 },
		{ Id = "rbxassetid://77527200812892", Seek = 0.00, Gain = 0.78 },
		{ Id = "rbxassetid://83752928512674", Seek = 0.00, Gain = 0.78 },
	},
	StepMetal = {
		{ Id = "rbxassetid://75950033797047", Seek = 0.00, Gain = 0.57 },
		{ Id = "rbxassetid://127422762381983", Seek = 0.00, Gain = 0.57 },
		{ Id = "rbxassetid://126884984695928", Seek = 0.00, Gain = 0.57 },
		{ Id = "rbxassetid://88927161487562", Seek = 0.00, Gain = 0.57 },
	},
	StepWater = {
		{ Id = "rbxassetid://93647738452026", Seek = 0.00, Gain = 0.65 },
		{ Id = "rbxassetid://126621588961574", Seek = 0.00, Gain = 0.65 },
		{ Id = "rbxassetid://118929565677277", Seek = 0.00, Gain = 0.65 },
		{ Id = "rbxassetid://137937266219804", Seek = 0.00, Gain = 0.65 },
	},
	AlertTone = {
		{ Id = "rbxassetid://118568900017904", Seek = 0.00, Gain = 0.63 },
		{ Id = "rbxassetid://133420996964805", Seek = 0.00, Gain = 0.63 },
		{ Id = "rbxassetid://137398892869919", Seek = 0.00, Gain = 0.63 },
		{ Id = "rbxassetid://80508771516871", Seek = 0.00, Gain = 0.63 },
	},
}

local BY_PRIMARY: { [string]: { SoundVariant } } = {}
for _, list in VARIANTS_BY_KEY do
	for _, entry in list do
		table.freeze(entry)
	end
	table.freeze(list)
	if #list > 0 then
		BY_PRIMARY[list[1].Id] = list
	end
end
table.freeze(VARIANTS_BY_KEY)
table.freeze(BY_PRIMARY)

SoundVariants.ByKey = VARIANTS_BY_KEY

local rng = Random.new()
local lastPicked: { [string]: SoundVariant } = {}

function SoundVariants.ForPrimary(soundId: string): { SoundVariant }?
	return BY_PRIMARY[soundId]
end

function SoundVariants.Pick(soundId: string, isReady: ((string) -> boolean)?): SoundVariant?
	local list = BY_PRIMARY[soundId]
	if not list or #list == 0 then
		return nil
	end

	local pool: { SoundVariant }
	if isReady then
		local ready: { SoundVariant } = {}
		for _, variant in list do
			if isReady(variant.Id) then
				table.insert(ready, variant)
			end
		end
		if #ready == 0 then
			local fallback = list[1]
			lastPicked[soundId] = fallback
			return fallback
		end
		pool = ready
	else
		pool = list
	end

	local chosen: SoundVariant
	if #pool == 1 then
		chosen = pool[1]
	else
		local prev = lastPicked[soundId]
		local prevIdx: number? = nil
		if prev then
			for i, variant in pool do
				if variant == prev then
					prevIdx = i
					break
				end
			end
		end
		if prevIdx then
			local idx = rng:NextInteger(1, #pool - 1)
			if idx >= prevIdx then
				idx += 1
			end
			chosen = pool[idx]
		else
			chosen = pool[rng:NextInteger(1, #pool)]
		end
	end

	lastPicked[soundId] = chosen
	return chosen
end

return table.freeze(SoundVariants)
