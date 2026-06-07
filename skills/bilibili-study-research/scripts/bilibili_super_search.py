#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
B 站学习视频超级检索脚本。

默认使用 B 站网页端搜索接口做候选召回，再基于标题、简介、标签、UP 主、
播放量、收藏量和可选字幕进行重排序。该接口不是 B 站开放平台承诺的正式
OpenAPI，因此脚本始终保留清晰错误信息，方便回退到网页搜索或浏览器自动化。
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import html
import json
import math
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import asdict, dataclass, field
from pathlib import Path
from typing import Any, Dict, Iterable, List, Optional, Sequence, Tuple


SEARCH_API = "https://api.bilibili.com/x/web-interface/search/type"
DETAIL_API = "https://api.bilibili.com/x/web-interface/view"
PLAYER_API = "https://api.bilibili.com/x/player/v2"
USER_AGENT = (
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
    "AppleWebKit/537.36 (KHTML, like Gecko) "
    "Chrome/124.0 Safari/537.36"
)

DEFAULT_EXPANDERS = [
    "",
    " 教程",
    " 入门",
    " 实战",
    " 案例",
    " 项目",
    " 系列",
    " 合集",
    " 虚拟调试",
    " 调试",
]

SERIES_WORDS = ["系列", "合集", "全集", "连载", "课程", "第", "P1", "课"]
PRACTICAL_WORDS = ["实战", "案例", "项目", "操作", "演示", "虚拟调试", "完整流程", "从零"]
LOW_SIGNAL_WORDS = ["转载", "混剪", "无讲解", "纯展示", "水视频", "标题党"]


@dataclass
class VideoCandidate:
    bvid: str
    title: str
    url: str
    author: str = ""
    mid: Optional[int] = None
    description: str = ""
    tag: str = ""
    typename: str = ""
    duration: str = ""
    play: int = 0
    favorites: int = 0
    like: int = 0
    pubdate: Optional[int] = None
    hit_columns: List[str] = field(default_factory=list)
    source_query: str = ""
    score: float = 0.0
    reasons: List[str] = field(default_factory=list)
    detail_loaded: bool = False
    subtitle_loaded: bool = False
    subtitle_excerpt: str = ""


def log(message: str) -> None:
    print(message, file=sys.stderr)


def clean_text(value: Any) -> str:
    text = "" if value is None else str(value)
    text = re.sub(r"<[^>]+>", "", text)
    text = html.unescape(text)
    text = re.sub(r"\s+", " ", text)
    return text.strip()


def parse_count(value: Any) -> int:
    if value is None:
        return 0
    if isinstance(value, (int, float)):
        return int(value)
    text = str(value).strip()
    try:
        if text.endswith("万"):
            return int(float(text[:-1]) * 10000)
        return int(float(text))
    except ValueError:
        return 0


def request_json(url: str, params: Optional[Dict[str, Any]] = None, timeout: int = 20) -> Dict[str, Any]:
    if params:
        url = url + "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(
        url,
        headers={
            "User-Agent": USER_AGENT,
            "Referer": "https://search.bilibili.com/",
            "Accept": "application/json,text/plain,*/*",
        },
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        body = resp.read().decode("utf-8", errors="replace")
    data = json.loads(body)
    if data.get("code") not in (0, None):
        raise RuntimeError(f"B站接口返回错误 code={data.get('code')} message={data.get('message')}")
    return data


def build_queries(topic: str, extra_queries: Sequence[str], no_expand: bool) -> List[str]:
    queries: List[str] = []
    if no_expand:
        queries.append(topic)
    else:
        for suffix in DEFAULT_EXPANDERS:
            queries.append((topic + suffix).strip())
    queries.extend(q.strip() for q in extra_queries if q.strip())

    seen = set()
    deduped = []
    for q in queries:
        if q and q not in seen:
            seen.add(q)
            deduped.append(q)
    return deduped


def extract_keywords(topic: str, terms: Sequence[str]) -> List[str]:
    raw = [topic]
    raw.extend(terms)
    tokens: List[str] = []
    for item in raw:
        for token in re.split(r"[\s,，;；/|]+", item.strip()):
            token = token.strip()
            if len(token) >= 2:
                tokens.append(token)
    seen = set()
    result = []
    for token in tokens:
        key = token.lower()
        if key not in seen:
            seen.add(key)
            result.append(token)
    return result


def search_bilibili(query: str, pages: int, delay: float, retries: int = 2) -> List[VideoCandidate]:
    candidates: List[VideoCandidate] = []
    for page in range(1, pages + 1):
        params = {"search_type": "video", "keyword": query, "page": page}
        data: Optional[Dict[str, Any]] = None
        for attempt in range(retries + 1):
            try:
                data = request_json(SEARCH_API, params)
                break
            except urllib.error.HTTPError as exc:
                if exc.code == 412:
                    wait = max(delay, 1.0) * (attempt + 2)
                    log(f"触发 B 站限流 `{query}` 第 {page} 页，等待 {wait:.1f}s 后重试")
                    time.sleep(wait)
                    continue
                log(f"检索 `{query}` 第 {page} 页失败：HTTP {exc.code}")
                break
            except Exception as exc:  # noqa: BLE001
                log(f"检索 `{query}` 第 {page} 页失败：{exc}")
                break
        if data is None:
            break
        result = data.get("data", {}).get("result") or []
        log(f"检索 `{query}` 第 {page} 页：{len(result)} 条")
        for item in result:
            bvid = item.get("bvid")
            if not bvid:
                continue
            candidates.append(
                VideoCandidate(
                    bvid=str(bvid),
                    title=clean_text(item.get("title")),
                    url=f"https://www.bilibili.com/video/{bvid}",
                    author=clean_text(item.get("author") or item.get("uname")),
                    mid=item.get("mid"),
                    description=clean_text(item.get("description") or item.get("desc")),
                    tag=clean_text(item.get("tag")),
                    typename=clean_text(item.get("typename")),
                    duration=clean_text(item.get("duration")),
                    play=parse_count(item.get("play")),
                    favorites=parse_count(item.get("favorites")),
                    like=parse_count(item.get("like")),
                    pubdate=item.get("pubdate"),
                    hit_columns=list(item.get("hit_columns") or []),
                    source_query=query,
                )
            )
        time.sleep(delay)
    return candidates


def dedupe(candidates: Iterable[VideoCandidate]) -> List[VideoCandidate]:
    by_bvid: Dict[str, VideoCandidate] = {}
    for candidate in candidates:
        existing = by_bvid.get(candidate.bvid)
        if existing is None:
            by_bvid[candidate.bvid] = candidate
            continue
        existing.source_query += f" | {candidate.source_query}"
        existing.hit_columns = sorted(set(existing.hit_columns + candidate.hit_columns))
        existing.play = max(existing.play, candidate.play)
        existing.favorites = max(existing.favorites, candidate.favorites)
        existing.like = max(existing.like, candidate.like)
    return list(by_bvid.values())


def enrich_detail(candidate: VideoCandidate) -> Optional[int]:
    data = request_json(DETAIL_API, {"bvid": candidate.bvid})
    detail = data.get("data") or {}
    if not detail:
        return None
    candidate.title = clean_text(detail.get("title") or candidate.title)
    candidate.description = clean_text(detail.get("desc") or candidate.description)
    owner = detail.get("owner") or {}
    stat = detail.get("stat") or {}
    candidate.author = clean_text(owner.get("name") or candidate.author)
    candidate.mid = owner.get("mid") or candidate.mid
    candidate.play = parse_count(stat.get("view") or candidate.play)
    candidate.favorites = parse_count(stat.get("favorite") or candidate.favorites)
    candidate.like = parse_count(stat.get("like") or candidate.like)
    candidate.pubdate = detail.get("pubdate") or candidate.pubdate
    candidate.detail_loaded = True
    pages = detail.get("pages") or []
    if pages:
        return pages[0].get("cid")
    return None


def fetch_subtitle_excerpt(candidate: VideoCandidate, cid: Optional[int], keywords: Sequence[str]) -> None:
    if not cid:
        return
    try:
        data = request_json(PLAYER_API, {"bvid": candidate.bvid, "cid": cid})
        subtitles = ((data.get("data") or {}).get("subtitle") or {}).get("subtitles") or []
        if not subtitles:
            return
        subtitle_url = subtitles[0].get("subtitle_url") or ""
        if subtitle_url.startswith("//"):
            subtitle_url = "https:" + subtitle_url
        if not subtitle_url:
            return
        subtitle = request_json(subtitle_url, None)
        texts = [clean_text(line.get("content")) for line in subtitle.get("body", []) if line.get("content")]
        joined = " ".join(texts)
        candidate.subtitle_loaded = bool(joined)
        candidate.subtitle_excerpt = make_excerpt(joined, keywords)
    except Exception as exc:  # noqa: BLE001
        candidate.reasons.append(f"字幕读取失败：{exc}")


def make_excerpt(text: str, keywords: Sequence[str], width: int = 120) -> str:
    if not text:
        return ""
    lower = text.lower()
    positions = [lower.find(k.lower()) for k in keywords if k and lower.find(k.lower()) >= 0]
    if not positions:
        return clean_text(text[:width])
    pos = min(positions)
    start = max(0, pos - width // 2)
    end = min(len(text), start + width)
    return clean_text(text[start:end])


def score_candidate(
    candidate: VideoCandidate,
    required: Sequence[str],
    nice: Sequence[str],
    negative: Sequence[str],
    topic_keywords: Sequence[str],
) -> None:
    title = candidate.title.lower()
    desc = candidate.description.lower()
    tag = candidate.tag.lower()
    subtitle = candidate.subtitle_excerpt.lower()
    haystack = " ".join([title, desc, tag, candidate.author.lower(), subtitle])

    score = 0.0
    reasons: List[str] = []
    missing_required = False

    for keyword in topic_keywords:
        k = keyword.lower()
        if not k:
            continue
        if k in title:
            score += 24
            reasons.append(f"标题命中 `{keyword}`")
        elif k in desc:
            score += 10
            reasons.append(f"简介命中 `{keyword}`")
        elif k in tag:
            score += 8
            reasons.append(f"标签命中 `{keyword}`")
        elif k in subtitle:
            score += 14
            reasons.append(f"字幕命中 `{keyword}`")

    for keyword in required:
        if keyword.lower() in haystack:
            score += 18
            reasons.append(f"必备词命中 `{keyword}`")
        else:
            score -= 80
            missing_required = True
            reasons.append(f"缺少必备词 `{keyword}`")

    for keyword in nice:
        if keyword.lower() in haystack:
            score += 8
            reasons.append(f"加分词命中 `{keyword}`")

    for keyword in list(negative) + LOW_SIGNAL_WORDS:
        if keyword and keyword.lower() in haystack:
            score -= 18
            reasons.append(f"风险词 `{keyword}`")

    if any(word.lower() in haystack for word in SERIES_WORDS):
        score += 10
        reasons.append("疑似系列/课程内容")
    if any(word.lower() in haystack for word in PRACTICAL_WORDS):
        score += 10
        reasons.append("偏实操或项目")

    if candidate.play:
        score += min(18, math.log10(candidate.play + 1) * 4)
    if candidate.favorites:
        score += min(16, math.log10(candidate.favorites + 1) * 5)
    if candidate.like:
        score += min(10, math.log10(candidate.like + 1) * 3)

    if "title" in candidate.hit_columns:
        score += 6
    if "description" in candidate.hit_columns:
        score += 4
    if "tag" in candidate.hit_columns:
        score += 4

    if missing_required:
        score = min(score, 30)

    candidate.score = round(score, 2)
    candidate.reasons = reasons[:8]


def format_date(timestamp: Optional[int]) -> str:
    if not timestamp:
        return ""
    return dt.datetime.fromtimestamp(int(timestamp)).strftime("%Y-%m-%d")


def quality_label(score: float) -> str:
    if score >= 80:
        return "强推荐"
    if score >= 55:
        return "可优先看"
    if score >= 35:
        return "可补充"
    return "低优先级"


def write_json(path: Path, candidates: Sequence[VideoCandidate], meta: Dict[str, Any]) -> None:
    payload = {"meta": meta, "items": [asdict(item) for item in candidates]}
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")


def write_csv(path: Path, candidates: Sequence[VideoCandidate]) -> None:
    with path.open("w", encoding="utf-8-sig", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["score", "label", "title", "author", "play", "favorites", "like", "pubdate", "url", "reasons"])
        for item in candidates:
            writer.writerow(
                [
                    item.score,
                    quality_label(item.score),
                    item.title,
                    item.author,
                    item.play,
                    item.favorites,
                    item.like,
                    format_date(item.pubdate),
                    item.url,
                    "；".join(item.reasons),
                ]
            )


def write_markdown(path: Path, candidates: Sequence[VideoCandidate], meta: Dict[str, Any]) -> None:
    lines = [
        f"# B 站学习视频检索报告：{meta['topic']}",
        "",
        f"- 生成时间：{dt.datetime.now().strftime('%Y-%m-%d %H:%M:%S')}",
        f"- 查询词数量：{len(meta['queries'])}",
        f"- 候选数量：{meta['candidate_count']}",
        f"- 输出数量：{len(candidates)}",
        f"- 字幕精筛：{'启用' if meta.get('subtitles') else '未启用'}",
        "",
        "## 推荐清单",
        "",
        "| 排名 | 评分 | 结论 | 标题 | UP 主 | 播放 | 收藏 | 日期 | 推荐理由 | 链接 |",
        "| --- | ---: | --- | --- | --- | ---: | ---: | --- | --- | --- |",
    ]
    for index, item in enumerate(candidates, start=1):
        reasons = "；".join(item.reasons[:4]).replace("|", "/")
        title = item.title.replace("|", "/")
        lines.append(
            f"| {index} | {item.score:.2f} | {quality_label(item.score)} | {title} | "
            f"{item.author} | {item.play} | {item.favorites} | {format_date(item.pubdate)} | "
            f"{reasons} | [打开]({item.url}) |"
        )

    lines.extend(["", "## 建议观看顺序", ""])
    strong = [item for item in candidates if item.score >= 55]
    supplement = [item for item in candidates if item.score < 55]
    for index, item in enumerate(strong[:8], start=1):
        lines.append(f"{index}. {item.title} - {item.author}")
    if supplement:
        lines.extend(["", "补充候选："])
        for item in supplement[:5]:
            lines.append(f"- {item.title} - {item.author}")

    lines.extend(["", "## 查询词", ""])
    for q in meta["queries"]:
        lines.append(f"- `{q}`")

    subtitle_items = [item for item in candidates if item.subtitle_excerpt]
    if subtitle_items:
        lines.extend(["", "## 字幕命中摘录", ""])
        for item in subtitle_items[:10]:
            lines.append(f"- `{item.title}`：{item.subtitle_excerpt}")

    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def parse_args(argv: Optional[Sequence[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="B 站学习视频超级检索与整理")
    parser.add_argument("topic", help="学习主题，例如：Process Simulate 传送带")
    parser.add_argument("--query", action="append", default=[], help="额外查询词，可重复传入")
    parser.add_argument("--required", action="append", default=[], help="必须重点匹配的关键词，可重复传入")
    parser.add_argument("--nice", action="append", default=[], help="加分关键词，可重复传入")
    parser.add_argument("--negative", action="append", default=[], help="降权关键词，可重复传入")
    parser.add_argument("--pages", type=int, default=1, help="每个查询词抓取页数，默认 1")
    parser.add_argument("--max-queries", type=int, default=6, help="最多使用的查询词数量，默认 6，避免触发限流")
    parser.add_argument("--limit", type=int, default=20, help="最终输出条数，默认 20")
    parser.add_argument("--min-score", type=float, default=35.0, help="最低输出评分，默认 35")
    parser.add_argument("--max-enrich", type=int, default=30, help="最多增强详情的候选数，默认 30")
    parser.add_argument("--subtitles", action="store_true", help="尝试读取候选视频字幕并参与评分")
    parser.add_argument("--no-expand", action="store_true", help="不自动扩展查询词")
    parser.add_argument("--delay", type=float, default=0.9, help="请求间隔秒数，默认 0.9")
    parser.add_argument("--out", default="", help="输出路径；默认打印 Markdown 到 stdout")
    parser.add_argument("--format", choices=["md", "json", "csv"], default="md", help="输出格式")
    return parser.parse_args(argv)


def main(argv: Optional[Sequence[str]] = None) -> int:
    args = parse_args(argv)
    queries = build_queries(args.topic, args.query, args.no_expand)[: max(1, args.max_queries)]
    topic_keywords = extract_keywords(args.topic, list(args.required) + list(args.nice))

    try:
        all_candidates: List[VideoCandidate] = []
        for query in queries:
            all_candidates.extend(search_bilibili(query, max(1, args.pages), args.delay))
            time.sleep(args.delay)
        candidates = dedupe(all_candidates)
        log(f"去重后候选：{len(candidates)} 条")

        for candidate in candidates[: max(0, args.max_enrich)]:
            cid = None
            try:
                cid = enrich_detail(candidate)
                time.sleep(args.delay)
            except Exception as exc:  # noqa: BLE001
                candidate.reasons.append(f"详情增强失败：{exc}")
            if args.subtitles:
                fetch_subtitle_excerpt(candidate, cid, topic_keywords)
                time.sleep(args.delay)

        for candidate in candidates:
            score_candidate(candidate, args.required, args.nice, args.negative, topic_keywords)

        candidates.sort(key=lambda item: item.score, reverse=True)
        candidates = [item for item in candidates if item.score >= args.min_score]
        candidates = candidates[: args.limit]

        meta = {
            "topic": args.topic,
            "queries": queries,
            "candidate_count": len(all_candidates),
            "deduped_count": len(dedupe(all_candidates)),
            "subtitles": args.subtitles,
            "min_score": args.min_score,
        }

        if args.out:
            path = Path(args.out)
            path.parent.mkdir(parents=True, exist_ok=True)
            if args.format == "json":
                write_json(path, candidates, meta)
            elif args.format == "csv":
                write_csv(path, candidates)
            else:
                write_markdown(path, candidates, meta)
            log(f"已输出：{path}")
        else:
            temp = Path("-")
            if args.format == "json":
                print(json.dumps({"meta": meta, "items": [asdict(item) for item in candidates]}, ensure_ascii=False, indent=2))
            elif args.format == "csv":
                raise RuntimeError("CSV 输出必须使用 --out 指定文件路径。")
            else:
                lines_path = Path("__stdout_report.md")
                write_markdown(lines_path, candidates, meta)
                print(lines_path.read_text(encoding="utf-8"))
                try:
                    lines_path.unlink()
                except OSError:
                    pass
        return 0
    except (urllib.error.URLError, TimeoutError, RuntimeError, json.JSONDecodeError) as exc:
        print(f"检索失败：{exc}", file=sys.stderr)
        print("建议回退：使用网页搜索 `site:bilibili.com 主题词` 或浏览器自动化打开 B 站搜索页。", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
