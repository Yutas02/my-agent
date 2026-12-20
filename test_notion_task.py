import os
import sys
import requests
notion_key=os.environ.get('NOTION_KEY')
if not notion_key:
    raise ValueError("環境変数 NOTION_KEYがセットされていません。exportコマンドを使用してAPIをセットしてください。")

# タスク
TASK_DB_ID = "42d75c81-0bef-808b-9808-fe96ed422420"
TASK_DATA_SOURCE_ID = "42d75c81-0bef-80fc-8afb-000b2ec58be5"

# メモ
MEMO_DB_ID = "42d75c81-0bef-8099-a326-f0400c5af598"
MEMO_DATA_SOURCE_ID = "42d75c81-0bef-801b-8134-000beffc5df9"

notion_task_url=f"https://api.notion.com/v1/data_sources/{TASK_DATA_SOURCE_ID}/query"
notion_memo_url=f"https://api.notion.com/v1/data_sources/{MEMO_DATA_SOURCE_ID}/query"


notion_headers={
    "Authorization":f"Bearer {notion_key}",
    "Content-Type":"application/json",
    "Notion-Version":"2025-09-03"
}








def get_notion_task():
    not_done=[]
    notion_task_res=requests.post(notion_task_url,headers=notion_headers,json={})
    for page in notion_task_res.json()["results"]:
        status_obj = page["properties"]["ステータス"]["status"]
        due_obj = page["properties"]["期限"]["date"]
        title_objs = page["properties"]["名前"].get("title", [])

        status = status_obj["name"] if status_obj else "ステータスなし"
        due = due_obj["start"] if due_obj else "なし"
        title = "".join(obj["plain_text"] for obj in title_objs) or "（名前なし）"

        if status not in {"Done", "中止", "完了"}:
            not_done.append(f"- [{status}] {title}  | 期限: {due}")

    return not_done

def get_notion_memo():
    notion_memo_res=requests.post(notion_memo_url,headers=notion_headers,json={})
    memos=[]
    for page in notion_memo_res.json()["results"]:
        title_objs=page["properties"]["名前"].get("title",[])
        title="".join(obj["plain_text"] for obj in title_objs) or "（名前なし）"
        created=page["properties"]["作成日時"]["created_time"][:10]
        memos.append(f"- {title}  | 作成日: {created}")
    return memos
not_done_tasks=get_notion_task()
memos=get_notion_memo()

if not not_done_tasks:
    print("未完了のタスクはありません!")
else:
    human_readable_tasks=not_done_tasks.copy()
    human_readable_tasks.insert(0, f"\033[1;31m未完了のタスク:\033[0m")
    print("\n".join(human_readable_tasks))

if not memos:
    print("メモはありません")
else:
    human_readble_memos=memos.copy()
    human_readble_memos.insert(0, f"\n\033[1;34mメモ:\033[0m")
    print("\n".join(human_readble_memos))

        


