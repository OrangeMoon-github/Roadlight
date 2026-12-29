extends SceneTree
## Offline tile painter. Run from the project root with --headless --script.
## Ribbons wrap the seams, curve around eyes and break into short dry strokes.
const N=512
const PAINT={
	"birch":["574948","ac9c84","e5ddc5","fff3d9"],
	"aspen":["4b4846","85816a","b2b09a","e6dab1"],
	"linden":["3c3141","655053","92654e","cc935f"],
	"rowan":["44343b","674949","926052","d08a58"]
}
var rng=RandomNumberGenerator.new()
var tile:Image
var knots=[]
func ribbon(p:Vector2,len_px:int,width:float,ink:Color,sideways=false):
	var sweep=rng.randf_range(-.9,.9)
	for j in len_px:
		var t=float(j)/len_px
		var d=j-len_px*.5
		var belly=sin(PI*t)
		var half=width*(.23+.77*belly)*rng.randf_range(.85,1.12)
		var off=sweep*width*(.43*belly+t-.5)
		for i in range(floori(off-half),ceili(off+half)):
			var pos=p+(Vector2(d,i) if sideways else Vector2(i,d))
			var x=posmod(int(pos.x),N)
			var y=posmod(int(pos.y),N)
			tile.set_pixel(x,y,tile.get_pixel(x,y).blend(ink))

func paint(species:String):
	var pale=species in ["birch","aspen"]
	var palette=PAINT[species].map(func(h):return Color(h))
	tile=Image.create(N,N,false,Image.FORMAT_RGB8)
	tile.fill(palette[2])
	for pass_i in 4:
		var width=[25.,11.,4.,1.6][pass_i]
		for j in [80,160,350,600][pass_i]:
			var p=Vector2(rng.randi()%N,rng.randi()%N)
			var shade=rng.randf()
			var ink=palette[3] if shade>.72 else (palette[1] if shade>.15 else palette[0])
			var alpha=rng.randf_range(.1,.36)*(.66 if pale else 1.)
			var length=int(width*rng.randf_range(3.,13.))
			ribbon(p,length,width,Color(ink,alpha),pale and pass_i>1)
	if pale:
		for i in 96:
			var p=Vector2(rng.randi()%N,rng.randi()%N)
			var w=rng.randf_range(.6,3.1)
			ribbon(p+Vector2(0,3),int(11*w),w,Color(palette[3],.58),true)
			ribbon(p,int(13*w),w,Color(palette[0],rng.randf_range(.34,.97)),true)
	else:
		for i in 120:
			var p=Vector2(rng.randi()%N,rng.randi()%N)
			var l=rng.randi_range(19,88)
			ribbon(p+Vector2(3,-2),l,1.8,Color(palette[3],.33))
			ribbon(p,l,1.5,Color(palette[0],.51))
	var out=Image.create(N,N,false,Image.FORMAT_RGB8)
	knots=[Vector2(126,131),Vector2(363,344),Vector2(265,457)]
	for y in N:
		var wave=8.*sin(y*TAU/N*2.)+4.*sin(y*TAU/N*3.)
		for x in N:
			var p=Vector2(x,y)
			var q=p+Vector2(wave+4.*sin((x+2*y)*TAU/N*3.),3.*sin(x*TAU/N*3.)+1.8*sin((x+y)*TAU/N*6.))
			var eye=20.
			for i in knots.size():
				var d=(p-knots[i])/Vector2(19,29)
				if pale:d*=Vector2(.79,2.)
				var r=d.length()*(1.+i*.29)
				if r>=2.65:continue
				q.x-=d.x*17.*(1.-smoothstep(.44,2.65,r))
				eye=minf(eye,r)
			var col=tile.get_pixel(posmod(roundi(q.x),N),posmod(roundi(q.y),N))
			if eye<1.:
				var stain=.67 if eye<.49 else (.32 if eye<.82 else .55)
				col=col.lerp(palette[0],stain)
			elif eye<1.19:
				col=col.lerp(palette[3],.51)
			out.set_pixel(x,y,col)
	var path="res://assets/textures/vegetation/bark_"+species
	if out.save_png(path+".png")!=OK:return false
	out.bump_map_to_normal_map(1.85)
	return out.save_png(path+"_nor.png")==OK

func _initialize():
	rng.seed=82609
	for species in PAINT:
		if not paint(species):
			quit(1)
			return
		print("BARK ",species)
	quit()
