package com.example.myapplication

import android.app.AlertDialog
import android.content.ContentValues
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import android.os.Bundle
import android.text.InputType
import android.view.Gravity
import android.widget.*
import androidx.appcompat.app.AppCompatActivity
import java.text.NumberFormat
import java.text.SimpleDateFormat
import java.util.*

data class Transaction(val id: Long, val name: String, val category: String, val amount: Double, val income: Boolean, val date: String)

class FinanceDatabase(context: android.content.Context) : SQLiteOpenHelper(context, "finance.db", null, 1) {
    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL("CREATE TABLE transactions(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT,category TEXT,amount REAL,income INTEGER,date TEXT)")
        db.execSQL("CREATE TABLE budgets(category TEXT PRIMARY KEY,amount REAL)")
        db.execSQL("CREATE TABLE settings(pref_key TEXT PRIMARY KEY,value TEXT)")
    }
    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {}
    fun transactions(query: String = ""): List<Transaction> {
        val out = mutableListOf<Transaction>()
        readableDatabase.rawQuery("SELECT id,name,category,amount,income,date FROM transactions WHERE name LIKE ? OR category LIKE ? ORDER BY date DESC,id DESC", arrayOf("%$query%","%$query%")).use { c ->
            while (c.moveToNext()) out.add(Transaction(c.getLong(0),c.getString(1),c.getString(2),c.getDouble(3),c.getInt(4)==1,c.getString(5)))
        }
        return out
    }
    fun save(t: Transaction) {
        val v=ContentValues().apply { put("name",t.name);put("category",t.category);put("amount",t.amount);put("income",if(t.income)1 else 0);put("date",t.date) }
        if(t.id==0L) writableDatabase.insert("transactions",null,v) else writableDatabase.update("transactions",v,"id=?",arrayOf(t.id.toString()))
    }
    fun delete(id:Long){writableDatabase.delete("transactions","id=?",arrayOf(id.toString()))}
    fun budget(c:String):Double { readableDatabase.rawQuery("SELECT amount FROM budgets WHERE category=?",arrayOf(c)).use{if(it.moveToFirst())return it.getDouble(0)};return 0.0 }
    fun saveBudget(c:String,a:Double){writableDatabase.insertWithOnConflict("budgets",null,ContentValues().apply{put("category",c);put("amount",a)},SQLiteDatabase.CONFLICT_REPLACE)}
    fun get(k:String,d:String):String{readableDatabase.rawQuery("SELECT value FROM settings WHERE pref_key=?",arrayOf(k)).use{if(it.moveToFirst())return it.getString(0)};return d}
    fun set(k:String,v:String){writableDatabase.insertWithOnConflict("settings",null,ContentValues().apply{put("pref_key",k);put("value",v)},SQLiteDatabase.CONFLICT_REPLACE)}
}

class MainActivity : AppCompatActivity() {
    private lateinit var db: FinanceDatabase
    private lateinit var body: LinearLayout
    private var page="Dashboard"
    private var currency="$"
    private val green=0xff168464.toInt()
    private val dark=0xff1b2733.toInt()
    private val muted=0xff697784.toInt()

    override fun onCreate(savedInstanceState:Bundle?){super.onCreate(savedInstanceState);db=FinanceDatabase(this);currency=db.get("currency","$");if(db.get("account","").isBlank())welcome() else app()}
    private fun welcome(){
        val root=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;gravity=Gravity.CENTER;setPadding(28,24,28,24)}
        root.addView(text("Pennywise",30,dark,true));root.addView(text("Your money, made clear",16,muted,false))
        val email=EditText(this).apply{hint="Email"}
        val password=EditText(this).apply{hint="Password";inputType=InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD}
        root.addView(email,lp());root.addView(password,lp())
        val sign=Button(this).apply{text="Email sign-in (Firebase setup required)";setOnClickListener{toast("Connect Firebase Authentication to enable email sign-in")}}
        root.addView(sign,lp())
        root.addView(Button(this).apply{text="Continue anonymously";setOnClickListener{db.set("account","anonymous");db.set("profile","Guest");app()}},lp())
        setContentView(root)
    }
    private fun app(){
        val root=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL}
        root.addView(text("Pennywise",25,dark,true))
        body=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setPadding(18,8,18,12)}
        val scroll=ScrollView(this).apply{addView(body)}
        root.addView(scroll,LinearLayout.LayoutParams(-1,0,1f))
        val nav=LinearLayout(this)
        listOf("Dashboard","Transactions","Budgets","Insights","Settings").forEach{n->nav.addView(TextView(this).apply{text=n;gravity=Gravity.CENTER;setPadding(3,14,3,14);setTextColor(if(page==n)green else muted);setOnClickListener{page=n;render()}},LinearLayout.LayoutParams(0,-2,1f))}
        root.addView(nav);setContentView(root);render()
    }
    private fun render(){body.removeAllViews();when(page){"Dashboard"->dashboard();"Transactions"->transactions();"Budgets"->budgets();"Insights"->insights();else->settings()}}
    private fun dashboard(){
        val all=db.transactions();val inc=all.filter{it.income}.sumOf{it.amount};val exp=all.filter{!it.income}.sumOf{it.amount}
        card{addView(text("AVAILABLE BALANCE",12,muted,true));addView(text(money(inc-exp),34,dark,true));addView(text("Income  ${money(inc)}    Expenses  ${money(exp)}",14,muted,false))}
        heading("Monthly overview")
        val month=SimpleDateFormat("yyyy-MM",Locale.US).format(Date());val m=all.filter{it.date.startsWith(month)}
        card{addView(text("This month",14,muted,true));addView(text("Income ${money(m.filter{it.income}.sumOf{it.amount})}  ·  Spent ${money(m.filter{!it.income}.sumOf{it.amount})}",16,dark,true))}
        heading("Recent transactions");all.take(6).forEach{transactionRow(it)}
        if(all.isEmpty())body.addView(text("Add your first transaction to get started.",14,muted,false))
        action("+ Add transaction"){edit(null)}
    }
    private fun transactions(){
        val search=EditText(this).apply{hint="Search transactions";setSingleLine()}
        body.addView(search,lp())
        search.setOnEditorActionListener{_,_,_->body.removeAllViews();val q=search.text.toString();heading("Results");db.transactions(q).forEach{transactionRow(it,true)};true}
        heading("All transactions");db.transactions().forEach{transactionRow(it,true)}
        action("+ Add transaction"){edit(null)};action("Export CSV"){export()}
    }
    private fun budgets(){
        heading("Monthly budgets")
        val month=SimpleDateFormat("yyyy-MM",Locale.US).format(Date())
        val spent=db.transactions().filter{!it.income&&it.date.startsWith(month)}.groupBy{it.category}.mapValues{e->e.value.sumOf{it.amount}}
        (spent.keys+listOf("Food","Transport","Home","Shopping","Health","Other")).distinct().sorted().forEach{c->
            val cap=db.budget(c);val used=spent[c]?:0.0
            card{addView(text(c,17,dark,true));addView(text(if(cap>0)"${money(used)} / ${money(cap)} · ${money((cap-used).coerceAtLeast(0.0))} remaining" else "${money(used)} spent · no limit",14,muted,false))
                if(cap>0)addView(ProgressBar(this@MainActivity,null,android.R.attr.progressBarStyleHorizontal).apply{max=100;progress=(used/cap*100).toInt().coerceIn(0,100);progressTintList=android.content.res.ColorStateList.valueOf(green)},lp())
                action("Set monthly limit"){val input=EditText(this@MainActivity).apply{hint="Amount";inputType=2 or 8192};AlertDialog.Builder(this@MainActivity).setTitle("$c budget").setView(input).setPositiveButton("Save"){_,_->input.text.toString().toDoubleOrNull()?.let{db.saveBudget(c,it);render()}}.setNegativeButton("Cancel",null).show()}
            }
        }
        action("+ Add transaction"){edit(null)}
    }
    private fun insights(){
        val all=db.transactions();val inc=all.filter{it.income}.sumOf{it.amount};val exp=all.filter{!it.income}.sumOf{it.amount}
        card{addView(text("INCOME VS EXPENSES",12,muted,true));addView(text("${money(inc)} income",19,green,true));addView(text("${money(exp)} expenses",19,dark,true))}
        heading("Category breakdown")
        val groups=all.filter{!it.income}.groupBy{it.category}.mapValues{it.value.sumOf{t->t.amount}}.toList().sortedByDescending{it.second}
        groups.forEach{(c,a)->card{addView(text(c,16,dark,true));addView(text(money(a),14,muted,false));addView(ProgressBar(this@MainActivity,null,android.R.attr.progressBarStyleHorizontal).apply{max=100;progress=if(exp>0)(a/exp*100).toInt() else 0;progressTintList=android.content.res.ColorStateList.valueOf(green)},lp())}}
        heading("Recent monthly spending")
        for(i in 0..2){val cal=Calendar.getInstance();cal.add(Calendar.MONTH,-i);val key=SimpleDateFormat("yyyy-MM",Locale.US).format(cal.time);val total=all.filter{!it.income&&it.date.startsWith(key)}.sumOf{it.amount};card{addView(text(SimpleDateFormat("MMMM yyyy",Locale.getDefault()).format(cal.time),15,dark,true));addView(text(money(total),14,muted,false))}}
    }
    private fun settings(){
        heading("Settings")
        card{addView(text("Profile · ${db.get("profile","Guest")}",17,dark,true));action("Edit profile"){val e=EditText(this@MainActivity).apply{setText(db.get("profile","Guest"))};AlertDialog.Builder(this@MainActivity).setTitle("Profile name").setView(e).setPositiveButton("Save"){_,_->db.set("profile",e.text.toString());render()}.show()}}
        card{addView(text("Currency · $currency",17,dark,true));action("Choose currency"){val options=arrayOf("USD · $","EUR · €","GBP · £","JPY · ¥","INR · ₹","CAD · C$");AlertDialog.Builder(this@MainActivity).setItems(options){_,i->currency=listOf("$","€","£","¥","₹","C$")[i];db.set("currency",currency);render()}.show()}}
        action("Toggle light / dark preference"){val n=if(db.get("theme","Light")=="Light")"Dark" else "Light";db.set("theme",n);toast("$n preference saved")}
        action("Export CSV"){export()}
        action("Sign out"){db.set("account","");welcome()}
        body.addView(text("Offline SQLite storage is active. Cloud sync is not configured.",13,muted,false))
    }
    private fun transactionRow(t:Transaction,editable:Boolean=false){
        val row=LinearLayout(this).apply{orientation=LinearLayout.HORIZONTAL;setPadding(12,10,12,10)}
        val info=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;addView(text(t.name,16,dark,true));addView(text("${t.category} · ${t.date}",12,muted,false))}
        row.addView(info,LinearLayout.LayoutParams(0,-2,1f));row.addView(text((if(t.income)"+" else "−")+money(t.amount),16,if(t.income)green else dark,true))
        if(editable)row.setOnClickListener{AlertDialog.Builder(this).setItems(arrayOf("Edit","Delete")){_,i->if(i==0)edit(t)else{db.delete(t.id);render()}}.show()}
        body.addView(row)
    }
    private fun edit(old:Transaction?){
        val box=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL}
        val name=EditText(this).apply{hint="Description";setText(old?.name?:"")}
        val amount=EditText(this).apply{hint="Amount";inputType=2 or 8192;setText(if(old==null)"" else old.amount.toString())}
        val cat=EditText(this).apply{hint="Category";setText(old?.category?:"")}
        val date=EditText(this).apply{hint="Date YYYY-MM-DD";setText(old?.date?:SimpleDateFormat("yyyy-MM-dd",Locale.US).format(Date()))}
        val type=Spinner(this).apply{adapter=ArrayAdapter(this@MainActivity,android.R.layout.simple_spinner_dropdown_item,listOf("Expense","Income"));setSelection(if(old?.income==true)1 else 0)}
        listOf(name,amount,cat,date,type).forEach{box.addView(it,lp())}
        AlertDialog.Builder(this).setTitle(if(old==null)"Add transaction" else "Edit transaction").setView(box).setNegativeButton("Cancel",null).setPositiveButton("Save"){_,_->val v=amount.text.toString().toDoubleOrNull();if(v==null||v<=0||name.text.isNullOrBlank()||cat.text.isNullOrBlank())toast("Enter a description, category, and valid amount")else{db.save(Transaction(old?.id?:0,name.text.toString(),cat.text.toString(),v,type.selectedItemPosition==1,date.text.toString()));render()}}.show()
    }
    private fun export(){
        val csv=buildString{append("description,category,amount,type,date\n");db.transactions().forEach{append("\"${it.name.replace("\"","") }\",\"${it.category}\",${it.amount},${if(it.income)"income" else "expense"},${it.date}\n")}}
        val send=android.content.Intent(android.content.Intent.ACTION_SEND).apply{type="text/csv";putExtra(android.content.Intent.EXTRA_SUBJECT,"Finance transactions");putExtra(android.content.Intent.EXTRA_TEXT,csv)}
        startActivity(android.content.Intent.createChooser(send,"Export transactions"))
    }
    private fun money(n:Double)=currency+NumberFormat.getNumberInstance().apply{minimumFractionDigits=2;maximumFractionDigits=2}.format(n)
    private fun heading(s:String){val t=text(s,18,dark,true);t.setPadding(0,18,0,8);body.addView(t)}
    private fun card(block:LinearLayout.()->Unit){val v=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setPadding(15,13,15,13);setBackgroundColor(-1);block()};body.addView(v,LinearLayout.LayoutParams(-1,-2).apply{bottomMargin=9})}
    private fun action(s:String,run:()->Unit){body.addView(Button(this).apply{text=s;isAllCaps=false;setOnClickListener{run()}},lp())}
    private fun text(s:String,size:Int,color:Int,bold:Boolean)=TextView(this).apply{text=s;textSize=size.toFloat();setTextColor(color);if(bold)setTypeface(null,android.graphics.Typeface.BOLD);setPadding(0,3,0,3)}
    private fun lp()=LinearLayout.LayoutParams(-1,-2).apply{bottomMargin=6}
    private fun toast(s:String)=Toast.makeText(this,s,Toast.LENGTH_SHORT).show()
}